import logging
import datetime
from flask import current_app
from app.database import get_db_cursor, check_db_connection

logger = logging.getLogger(__name__)

# Stopwords to filter during keyword extraction
STOPWORDS = {'a', 'an', 'the', 'and', 'or', 'in', 'on', 'at', 'to', 'for', 'with', 'by', 'about', 'of', 'my', 'i', 'need', 'help', 'want', 'project'}

def calculate_recommendations(category_id=None, keywords_str=None, preferred_date=None, preferred_time_start=None, preferred_time_end=None, mode=None):
    """
    Pure rule-based recommendation engine using a weighted scoring formula:
    Final Score = (w_exp * ExpertiseMatch) + (w_avail * AvailabilityScore) + (w_rating * RatingScore)
    Weights are configurable via app.config.
    """
    w_exp = current_app.config.get('REC_WEIGHT_EXPERTISE', 0.50)
    w_avail = current_app.config.get('REC_WEIGHT_AVAILABILITY', 0.30)
    w_rating = current_app.config.get('REC_WEIGHT_RATING', 0.20)

    # Clean keywords
    tokens = []
    if keywords_str:
        raw_tokens = keywords_str.lower().replace(',', ' ').replace('.', ' ').replace('/', ' ').split()
        tokens = [t for t in raw_tokens if len(t) > 2 and t not in STOPWORDS]

    db_connected, _ = check_db_connection()
    if not db_connected:
        return _mock_recommendations(category_id, tokens, preferred_date, w_exp, w_avail, w_rating)

    try:
        with get_db_cursor() as cursor:
            # 1. Fetch all active lecturers
            cursor.execute("""
                SELECT lp.id, lp.user_id, u.full_name, u.email, lp.title, lp.department,
                       lp.office_location, lp.biography, lp.average_rating, lp.total_reviews
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                WHERE u.status = 'ACTIVE'
            """)
            lecturers = cursor.fetchall()

            ranked_results = []

            for lecturer in lecturers:
                lec_id = lecturer['id']
                reasons = []

                # --- A. EXPERTISE MATCH (0 - 100) ---
                cursor.execute("""
                    SELECT le.id, le.category_id, le.expertise_name, le.proficiency_level, c.name AS category_name
                    FROM lecturer_expertise le
                    JOIN categories c ON le.category_id = c.id
                    WHERE le.lecturer_profile_id = %s
                """, (lec_id,))
                expertise_list = cursor.fetchall()

                expertise_score = 0.0
                matched_expertise = []

                # Category match check
                has_category_match = False
                highest_proficiency = 'NONE'

                if category_id:
                    cat_id_int = int(category_id)
                    for exp in expertise_list:
                        if exp['category_id'] == cat_id_int:
                            has_category_match = True
                            matched_expertise.append(exp)
                            if exp['proficiency_level'] == 'EXPERT':
                                highest_proficiency = 'EXPERT'
                            elif exp['proficiency_level'] == 'INTERMEDIATE' and highest_proficiency != 'EXPERT':
                                highest_proficiency = 'INTERMEDIATE'
                            elif highest_proficiency == 'NONE':
                                highest_proficiency = 'BEGINNER'

                if has_category_match:
                    base = 60.0
                    bonus = 30.0 if highest_proficiency == 'EXPERT' else (15.0 if highest_proficiency == 'INTERMEDIATE' else 5.0)
                    expertise_score = base + bonus
                    reasons.append(f"Category match with {highest_proficiency.title()} proficiency level.")
                else:
                    expertise_score = 10.0  # Base general academic competence

                # Keyword bonus matching
                if tokens:
                    lec_text = f"{lecturer['department']} {lecturer['biography'] or ''}".lower()
                    for exp in expertise_list:
                        lec_text += f" {exp['expertise_name'].lower()} {exp['category_name'].lower()}"

                    kw_matches = sum(1 for t in tokens if t in lec_text)
                    if kw_matches > 0:
                        kw_bonus = min(25.0, kw_matches * 8.0)
                        expertise_score = min(100.0, expertise_score + kw_bonus)
                        reasons.append(f"Matched {kw_matches} specific keyword(s) in profile/skills.")

                expertise_score = min(100.0, max(0.0, expertise_score))

                # --- B. AVAILABILITY SCORE (0 - 100) ---
                cursor.execute("""
                    SELECT id, slot_date, start_time, end_time, recurrence_type
                    FROM consultation_slots
                    WHERE lecturer_profile_id = %s
                      AND is_available = TRUE
                      AND slot_date >= CURRENT_DATE()
                    ORDER BY slot_date ASC, start_time ASC
                """, (lec_id,))
                slots = cursor.fetchall()

                availability_score = 0.0
                relevant_slots = []

                if not slots:
                    availability_score = 0.0
                    reasons.append("No upcoming availability slots listed currently.")
                elif preferred_date:
                    try:
                        pref_d = datetime.datetime.strptime(preferred_date, '%Y-%m-%d').date()
                        exact_slots = [s for s in slots if str(s['slot_date']) == preferred_date]

                        if exact_slots:
                            # Check time match if specified
                            time_match = False
                            if preferred_time_start and preferred_time_end:
                                for s in exact_slots:
                                    if str(s['start_time']) <= preferred_time_end and str(s['end_time']) >= preferred_time_start:
                                        time_match = True
                                        relevant_slots.append(s)

                            if time_match:
                                availability_score = 100.0
                                reasons.append(f"Exact match on preferred date ({preferred_date}) and time window.")
                            else:
                                availability_score = 80.0
                                relevant_slots = exact_slots
                                reasons.append(f"Available slots on preferred date ({preferred_date}).")
                        else:
                            # Check within ±2 days
                            nearby_slots = []
                            for s in slots:
                                slot_d = s['slot_date'] if isinstance(s['slot_date'], datetime.date) else datetime.datetime.strptime(str(s['slot_date']), '%Y-%m-%d').date()
                                if abs((slot_d - pref_d).days) <= 2:
                                    nearby_slots.append(s)

                            if nearby_slots:
                                availability_score = 50.0
                                relevant_slots = nearby_slots
                                reasons.append(f"Slots available within 2 days of {preferred_date}.")
                            else:
                                availability_score = 25.0
                                relevant_slots = slots[:2]
                                reasons.append("Slots available on alternative upcoming dates.")
                    except Exception:
                        availability_score = 40.0
                        relevant_slots = slots[:2]
                else:
                    # No preferred date given -> base score on slots volume
                    count = len(slots)
                    if count >= 3:
                        availability_score = 100.0
                        reasons.append(f"High availability ({count} open slots).")
                    elif count >= 1:
                        availability_score = 70.0
                        reasons.append(f"Available ({count} open slot(s)).")
                    relevant_slots = slots[:3]

                availability_score = min(100.0, max(0.0, availability_score))

                # --- C. RATING SCORE (0 - 100) ---
                raw_rating = float(lecturer['average_rating'] or 5.0)
                rating_score = min(100.0, max(0.0, (raw_rating / 5.0) * 100.0))
                reasons.append(f"Student feedback rating: {raw_rating:.1f}/5.0 ({lecturer['total_reviews']} reviews).")

                # --- D. FINAL WEIGHTED SCORE ---
                final_score = round(
                    (w_exp * expertise_score) +
                    (w_avail * availability_score) +
                    (w_rating * rating_score),
                    1
                )

                ranked_results.append({
                    "lecturer_profile_id": lec_id,
                    "user_id": lecturer['user_id'],
                    "full_name": lecturer['full_name'],
                    "title": lecturer['title'],
                    "department": lecturer['department'],
                    "office_location": lecturer['office_location'],
                    "biography": lecturer['biography'],
                    "average_rating": raw_rating,
                    "total_reviews": lecturer['total_reviews'],
                    "final_score": final_score,
                    "score_breakdown": {
                        "expertise_score": round(expertise_score, 1),
                        "availability_score": round(availability_score, 1),
                        "rating_score": round(rating_score, 1),
                        "weights": {
                            "expertise": w_exp,
                            "availability": w_avail,
                            "rating": w_rating
                        }
                    },
                    "relevant_expertise": matched_expertise if matched_expertise else expertise_list[:3],
                    "available_slots": relevant_slots if relevant_slots else slots[:2],
                    "match_reasons": reasons
                })

            # Sort descending by final score
            ranked_results.sort(key=lambda x: x['final_score'], reverse=True)
            return ranked_results

    except Exception as e:
        logger.error(f"Error calculating recommendations: {str(e)}")
        return _mock_recommendations(category_id, tokens, preferred_date, w_exp, w_avail, w_rating)


def _mock_recommendations(category_id, tokens, preferred_date, w_exp, w_avail, w_rating):
    """Dev mode mock recommendation generator implementing exact mathematical formula."""
    mock_data = [
        {
            "lecturer_profile_id": 1,
            "user_id": 2,
            "full_name": "Dr. Sarah Tan",
            "title": "Dr.",
            "department": "Department of Computer Science",
            "office_location": "Block B, Room 302",
            "biography": "Specializing in Mobile Apps (Flutter), Python Backend, and Software Engineering.",
            "average_rating": 4.85,
            "total_reviews": 18,
            "expertise_score": 95.0 if (not category_id or int(category_id) in [1, 2]) else 65.0,
            "availability_score": 90.0,
            "rating_score": 97.0,
            "relevant_expertise": [
                {"id": 1, "expertise_name": "Flutter & Dart Development", "proficiency_level": "EXPERT", "category_name": "Programming"},
                {"id": 2, "expertise_name": "Python & Flask Backend", "proficiency_level": "EXPERT", "category_name": "Programming"}
            ],
            "available_slots": [
                {"id": 1, "slot_date": preferred_date or "2026-08-20", "start_time": "10:00:00", "end_time": "11:00:00"},
                {"id": 2, "slot_date": preferred_date or "2026-08-20", "start_time": "14:00:00", "end_time": "15:00:00"}
            ],
            "match_reasons": [
                "Expert specialization in Flutter and Software Engineering",
                f"Open consultation slots on {preferred_date or 'upcoming schedule'}",
                "Excellent student feedback rating (4.85 ★)"
            ]
        },
        {
            "lecturer_profile_id": 2,
            "user_id": 3,
            "full_name": "Assoc. Prof. Ahmad Razak",
            "title": "Assoc. Prof.",
            "department": "Department of Artificial Intelligence",
            "office_location": "Block B, Room 410",
            "biography": "Head of AI Research Group focusing on Data Analytics and Database Architectures.",
            "average_rating": 4.70,
            "total_reviews": 24,
            "expertise_score": 95.0 if (category_id and int(category_id) == 3) else 70.0,
            "availability_score": 75.0,
            "rating_score": 94.0,
            "relevant_expertise": [
                {"id": 3, "expertise_name": "Relational Database Design & MySQL", "proficiency_level": "EXPERT", "category_name": "Database"},
                {"id": 4, "expertise_name": "Data Analytics & Statistics", "proficiency_level": "EXPERT", "category_name": "Database"}
            ],
            "available_slots": [
                {"id": 3, "slot_date": "2026-08-21", "start_time": "11:00:00", "end_time": "12:00:00"}
            ],
            "match_reasons": [
                "Strong background in Database Engineering and Data Analytics",
                "Available slots within this week",
                "High student rating (4.70 ★)"
            ]
        },
        {
            "lecturer_profile_id": 3,
            "user_id": 4,
            "full_name": "Dr. Kavita Nair",
            "title": "Dr.",
            "department": "Department of Information Systems",
            "office_location": "Block A, Room 205",
            "biography": "Academic advisor and FYP Coordinator specializing in Web Technologies and Mentorship.",
            "average_rating": 4.90,
            "total_reviews": 31,
            "expertise_score": 90.0 if (category_id and int(category_id) in [2, 5]) else 75.0,
            "availability_score": 60.0,
            "rating_score": 98.0,
            "relevant_expertise": [
                {"id": 5, "expertise_name": "FYP Defense Preparation", "proficiency_level": "EXPERT", "category_name": "FYP Mentorship"},
                {"id": 6, "expertise_name": "Tech Interview & Portfolio Review", "proficiency_level": "EXPERT", "category_name": "Career"}
            ],
            "available_slots": [
                {"id": 4, "slot_date": "2026-08-22", "start_time": "14:00:00", "end_time": "15:00:00"}
            ],
            "match_reasons": [
                "Specialist in FYP defense & career consultation",
                "Available appointments next week",
                "Top-tier student rating (4.90 ★)"
            ]
        }
    ]

    for item in mock_data:
        item["final_score"] = round(
            (w_exp * item["expertise_score"]) +
            (w_avail * item["availability_score"]) +
            (w_rating * item["rating_score"]),
            1
        )
        item["score_breakdown"] = {
            "expertise_score": item.pop("expertise_score"),
            "availability_score": item.pop("availability_score"),
            "rating_score": item.pop("rating_score"),
            "weights": {
                "expertise": w_exp,
                "availability": w_avail,
                "rating": w_rating
            }
        }

    mock_data.sort(key=lambda x: x["final_score"], reverse=True)
    return mock_data
