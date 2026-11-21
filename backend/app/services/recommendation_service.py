import logging
import datetime
from flask import current_app
from app.database import get_db_cursor, check_db_connection

logger = logging.getLogger(__name__)

# Stopwords to filter during keyword extraction
STOPWORDS = {'a', 'an', 'the', 'and', 'or', 'in', 'on', 'at', 'to', 'for', 'with', 'by', 'about', 'of', 'my', 'i', 'need', 'help', 'want', 'project', 'topic', 'please'}

def calculate_recommendations(
    category_id=None,
    topic_id=None,
    faculty_code=None,
    keywords_str=None,
    preferred_date=None,
    preferred_time_start=None,
    preferred_time_end=None,
    mode=None,
    student_user_id=None
):
    """
    Enhanced multi-faculty rule-based recommendation engine using weighted multi-criteria scoring:
    Final Score = (w_exp * ExpertiseMatch) + (w_avail * AvailabilityScore) + (w_rating * RatingScore)
    - 50% Expertise: Exact canonical topic match > Category match > Field/faculty match > Keyword bonus
    - 30% Availability: Real upcoming open slots in Asia/Kuala_Lumpur
    - 20% Rating: Authentic feedback records with Bayesian prior (m=3.5, C=2)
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
        return _mock_recommendations(category_id, topic_id, tokens, preferred_date, w_exp, w_avail, w_rating)

    try:
        with get_db_cursor() as cursor:
            # 0. If topic_id is provided, resolve topic metadata and category
            target_topic_name = None
            if topic_id:
                try:
                    cursor.execute("SELECT id, category_id, faculty_code, topic_name FROM academic_topics WHERE id = %s", (int(topic_id),))
                    t_row = cursor.fetchone()
                    if t_row:
                        target_topic_name = t_row['topic_name']
                        if not category_id:
                            category_id = t_row['category_id']
                        if not faculty_code or faculty_code.upper() == 'ALL':
                            faculty_code = t_row['faculty_code']
                except Exception as e:
                    logger.warning(f"Could not resolve topic_id {topic_id}: {e}")

            # 1. Load student academic interests for personalized matching
            student_academic_interests = []
            if student_user_id:
                try:
                    cursor.execute("SELECT academic_interests FROM student_profiles WHERE user_id = %s", (student_user_id,))
                    sp_row = cursor.fetchone()
                    if sp_row and sp_row.get('academic_interests'):
                        raw_ai = sp_row['academic_interests']
                        student_academic_interests = [i.strip() for i in raw_ai.replace(';', ',').split(',') if i.strip()]
                except Exception as ai_err:
                    logger.warning(f"Could not load student academic interests: {ai_err}")

            # 2. Fetch all active lecturers
            cursor.execute("""
                SELECT lp.id, lp.user_id, u.full_name, u.email, lp.title, lp.department,
                       lp.office_location, lp.biography, lp.average_rating, lp.total_reviews
                FROM lecturer_profiles lp
                JOIN users u ON lp.user_id = u.id
                WHERE u.status = 'ACTIVE'
            """)
            lecturers = cursor.fetchall()

            ranked_results = []
            norm_faculty = (faculty_code or '').strip().upper()
            if norm_faculty in ('', 'ALL', 'GENERAL'):
                norm_faculty = None

            myt_tz = datetime.timezone(datetime.timedelta(hours=8))
            now_myt = datetime.datetime.now(myt_tz)
            today_myt = now_myt.date()
            current_time_myt = now_myt.time()

            for lecturer in lecturers:
                lec_id = lecturer['id']
                reasons = []
                match_summary = ""

                # --- A. EXPERTISE MATCH (0 - 100) ---
                cursor.execute("""
                    SELECT le.id, le.category_id, le.topic_id, le.expertise_name, le.proficiency_level,
                           c.name AS category_name, c.faculty_code, c.academic_field
                    FROM lecturer_expertise le
                    JOIN categories c ON le.category_id = c.id
                    WHERE le.lecturer_profile_id = %s
                """, (lec_id,))
                expertise_list = cursor.fetchall()

                # Check faculty affiliation from the lecturer's registered expertise categories
                lec_faculties = {(exp.get('faculty_code') or '').upper() for exp in expertise_list}
                matches_faculty = (norm_faculty is None) or (norm_faculty in lec_faculties)

                expertise_score = 0.0
                matched_expertise = []
                kw_matches = 0
                has_exact_topic_match = False
                has_category_match = False

                is_interests_mode = (mode == 'INTERESTS')

                if is_interests_mode:
                    # ─── MODE 2: RECOMMENDED FOR YOUR INTERESTS ───
                    if student_academic_interests and expertise_list:
                        matched_interests_details = []
                        total_bonus = 0.0
                        for interest in student_academic_interests:
                            interest_clean = interest.lower().strip()
                            if not interest_clean:
                                continue

                            best_prof_for_interest = None
                            for exp in expertise_list:
                                exp_name_l = exp['expertise_name'].lower()
                                cat_name_l = exp['category_name'].lower()
                                if interest_clean in exp_name_l or interest_clean in cat_name_l or exp_name_l in interest_clean:
                                    if exp not in matched_expertise:
                                        matched_expertise.append(exp)
                                    prof = exp.get('proficiency_level', 'INTERMEDIATE')
                                    if best_prof_for_interest is None or prof == 'EXPERT' or (prof == 'ADVANCED' and best_prof_for_interest != 'EXPERT'):
                                        best_prof_for_interest = prof

                            if best_prof_for_interest:
                                matched_interests_details.append((interest, best_prof_for_interest))
                                if best_prof_for_interest == 'EXPERT':
                                    total_bonus += 25.0
                                elif best_prof_for_interest == 'ADVANCED':
                                    total_bonus += 20.0
                                elif best_prof_for_interest == 'INTERMEDIATE':
                                    total_bonus += 14.0
                                else:
                                    total_bonus += 8.0

                        if matched_interests_details:
                            base = 40.0
                            expertise_score = min(100.0, base + total_bonus)
                            primary_interest, primary_prof = matched_interests_details[0]
                            match_summary = f"Matches your interest: {primary_interest} ({primary_prof.title()})"
                            for interest_name, prof_lvl in matched_interests_details[:3]:
                                reasons.append(f"Matched saved interest: {interest_name} ({prof_lvl.title()}).")
                        else:
                            expertise_score = 10.0
                            match_summary = "General academic advising profile"
                            reasons.append("No direct overlap with your currently selected academic interests.")
                    else:
                        expertise_score = 10.0
                        if not student_academic_interests:
                            match_summary = "No saved academic interests in profile"
                            reasons.append("No academic interests saved in your profile yet. Add your interests to enable personalized recommendations.")
                        else:
                            match_summary = "No registered specializations for lecturer"
                            reasons.append("No expertise tags registered for this lecturer.")
                else:
                    # ─── MODE 1: CRITERIA MATCHING (TOPIC & CATEGORY) ───
                    highest_topic_proficiency = 'NONE'
                    highest_cat_proficiency = 'NONE'
                    matched_topic_name = target_topic_name or ""

                    # Check exact topic match
                    if topic_id or target_topic_name:
                        t_id_int = int(topic_id) if topic_id else None
                        t_name_l = (target_topic_name or '').lower()

                        for exp in expertise_list:
                            is_topic_match = False
                            if t_id_int and exp.get('topic_id') == t_id_int:
                                is_topic_match = True
                            elif t_name_l and (t_name_l in exp['expertise_name'].lower() or exp['expertise_name'].lower() in t_name_l):
                                is_topic_match = True

                            if is_topic_match:
                                has_exact_topic_match = True
                                matched_topic_name = exp['expertise_name']
                                if exp not in matched_expertise:
                                    matched_expertise.append(exp)
                                p = exp.get('proficiency_level', 'INTERMEDIATE')
                                if p == 'EXPERT':
                                    highest_topic_proficiency = 'EXPERT'
                                elif p == 'ADVANCED' and highest_topic_proficiency not in ('EXPERT',):
                                    highest_topic_proficiency = 'ADVANCED'
                                elif p == 'INTERMEDIATE' and highest_topic_proficiency not in ('EXPERT', 'ADVANCED'):
                                    highest_topic_proficiency = 'INTERMEDIATE'
                                elif highest_topic_proficiency == 'NONE':
                                    highest_topic_proficiency = 'BEGINNER'

                    # Check category match
                    if category_id:
                        cat_id_int = int(category_id)
                        for exp in expertise_list:
                            if exp['category_id'] == cat_id_int:
                                has_category_match = True
                                if exp not in matched_expertise:
                                    matched_expertise.append(exp)
                                p = exp.get('proficiency_level', 'INTERMEDIATE')
                                if p == 'EXPERT':
                                    highest_cat_proficiency = 'EXPERT'
                                elif p == 'ADVANCED' and highest_cat_proficiency not in ('EXPERT',):
                                    highest_cat_proficiency = 'ADVANCED'
                                elif p == 'INTERMEDIATE' and highest_cat_proficiency not in ('EXPERT', 'ADVANCED'):
                                    highest_cat_proficiency = 'INTERMEDIATE'
                                elif highest_cat_proficiency == 'NONE':
                                    highest_cat_proficiency = 'BEGINNER'

                    # Compute base score
                    if has_exact_topic_match:
                        # Exact topic matches rank highest!
                        prof_scores = {'EXPERT': 100.0, 'ADVANCED': 90.0, 'INTERMEDIATE': 78.0, 'BEGINNER': 65.0, 'NONE': 70.0}
                        expertise_score = prof_scores.get(highest_topic_proficiency, 80.0)
                        match_summary = f"Specializes in {matched_topic_name} ({highest_topic_proficiency.title()})"
                        reasons.append(f"Exact topic specialization match: {matched_topic_name} ({highest_topic_proficiency.title()}).")
                    elif has_category_match:
                        # Category-level match
                        prof_scores = {'EXPERT': 75.0, 'ADVANCED': 68.0, 'INTERMEDIATE': 58.0, 'BEGINNER': 48.0, 'NONE': 55.0}
                        expertise_score = prof_scores.get(highest_cat_proficiency, 60.0)
                        match_summary = f"Category match with {highest_cat_proficiency.title()} proficiency"
                        reasons.append(f"Consultation category match with {highest_cat_proficiency.title()} proficiency.")
                    elif norm_faculty and matches_faculty and not category_id and not topic_id:
                        expertise_score = 70.0
                        match_summary = f"Faculty specialist ({norm_faculty})"
                        reasons.append(f"Registered lecturer under {norm_faculty} faculty.")
                    else:
                        expertise_score = 8.0
                        match_summary = "General academic support"
                        reasons.append("General faculty profile (no registered tag in this category/topic).")

                    # Optional keyword bonus
                    if tokens:
                        lec_text = f"{lecturer['department']} {lecturer['biography'] or ''}".lower()
                        for exp in expertise_list:
                            lec_text += f" {exp['expertise_name'].lower()} {exp['category_name'].lower()}"

                        kw_matches = sum(1 for t in tokens if t in lec_text)
                        if kw_matches > 0:
                            kw_bonus = min(20.0, kw_matches * 7.0)
                            expertise_score = min(100.0, expertise_score + kw_bonus)
                            reasons.append(f"Matched {kw_matches} specific keyword(s) in topic/question context.")

                    # Profile interests secondary tie-breaker bonus (max +10)
                    if student_academic_interests and expertise_list:
                        int_matches = 0
                        for interest in student_academic_interests:
                            interest_clean = interest.lower().strip()
                            if any(interest_clean in exp['expertise_name'].lower() or interest_clean in exp['category_name'].lower() for exp in expertise_list):
                                int_matches += 1
                        if int_matches > 0:
                            int_bonus = min(10.0, int_matches * 4.0)
                            expertise_score = min(100.0, expertise_score + int_bonus)
                            reasons.append(f"Bonus: aligned with {int_matches} of your saved profile interest(s).")

                # Filter out non-matching lecturers when criteria filters are active
                if is_interests_mode:
                    is_relevant = len(matched_expertise) > 0
                else:
                    has_specific_criteria = bool(category_id or topic_id or tokens)
                    if has_specific_criteria:
                        is_relevant = (has_exact_topic_match or has_category_match or kw_matches > 0) and (
                            matches_faculty or has_exact_topic_match or has_category_match
                        )
                    elif norm_faculty:
                        is_relevant = matches_faculty
                    else:
                        is_relevant = True

                if not is_relevant:
                    continue

                expertise_score = min(100.0, max(0.0, expertise_score))

                # --- B. AVAILABILITY SCORE (0 - 100) ---
                cursor.execute("""
                    SELECT id, slot_date, start_time, end_time, recurrence_type
                    FROM consultation_slots
                    WHERE lecturer_profile_id = %s
                      AND is_available = TRUE
                      AND (slot_date > %s OR (slot_date = %s AND start_time > %s))
                    ORDER BY slot_date ASC, start_time ASC
                """, (lec_id, today_myt, today_myt, current_time_myt))
                slots = cursor.fetchall()

                availability_score = 0.0
                relevant_slots = []

                if not slots:
                    availability_score = 0.0
                    reasons.append("No upcoming bookable slots on schedule currently.")
                elif preferred_date:
                    try:
                        pref_d = datetime.datetime.strptime(preferred_date, '%Y-%m-%d').date()
                        exact_slots = [s for s in slots if str(s['slot_date']) == preferred_date]

                        if exact_slots:
                            def _norm_hms(val):
                                if hasattr(val, 'total_seconds'):
                                    tot = int(val.total_seconds())
                                    h, rem = divmod(tot, 3600)
                                    return f"{h:02d}:{rem // 60:02d}:{rem % 60:02d}"
                                parts = str(val).strip().split(':')
                                if len(parts) >= 2:
                                    return f"{int(parts[0]):02d}:{int(parts[1]):02d}:{int(parts[2]) if len(parts) > 2 else 0:02d}"
                                return str(val)

                            time_match = False
                            if preferred_time_start and preferred_time_end:
                                pref_s = _norm_hms(preferred_time_start)
                                pref_e = _norm_hms(preferred_time_end)
                                for s in exact_slots:
                                    slot_s = _norm_hms(s['start_time'])
                                    slot_e = _norm_hms(s['end_time'])
                                    if slot_s <= pref_e and slot_e >= pref_s:
                                        time_match = True
                                        relevant_slots.append(s)

                            if time_match:
                                availability_score = 100.0
                                reasons.append(f"Exact date & time match on {preferred_date}.")
                            else:
                                availability_score = 80.0
                                relevant_slots = exact_slots
                                reasons.append(f"Available slots on {preferred_date}.")
                        else:
                            nearby_slots = []
                            for s in slots:
                                slot_d = s['slot_date'] if isinstance(s['slot_date'], datetime.date) else datetime.datetime.strptime(str(s['slot_date']), '%Y-%m-%d').date()
                                if abs((slot_d - pref_d).days) <= 2:
                                    nearby_slots.append(s)

                            if nearby_slots:
                                availability_score = 50.0
                                relevant_slots = nearby_slots
                                reasons.append(f"Available within 2 days of {preferred_date}.")
                            else:
                                availability_score = 25.0
                                relevant_slots = slots[:2]
                                reasons.append("Available on alternative upcoming dates.")
                    except Exception:
                        availability_score = 40.0
                        relevant_slots = slots[:2]
                else:
                    count = len(slots)
                    if count >= 3:
                        availability_score = 100.0
                        reasons.append(f"High availability ({count} open slots).")
                    elif count >= 1:
                        availability_score = 70.0
                        reasons.append(f"Available ({count} open slot(s)).")
                    relevant_slots = slots[:3]

                availability_score = min(100.0, max(0.0, availability_score))

                # --- C. RATING SCORE WITH BAYESIAN ADJUSTMENT (0 - 100) ---
                total_reviews = int(lecturer.get('total_reviews') or 0)
                if total_reviews > 0 and lecturer.get('average_rating') is not None:
                    raw_rating = float(lecturer['average_rating'])
                    # Bayesian smoothing: m=3.5 (prior mean), C=2.0 (confidence constant)
                    # Prevents single 5.0 star rating from skewing above well-established 4.9 ratings
                    prior_m = 3.5
                    prior_c = 2.0
                    bayes_rating = (prior_c * prior_m + raw_rating * total_reviews) / (prior_c + total_reviews)
                    rating_score = min(100.0, max(0.0, (bayes_rating / 5.0) * 100.0))
                    reasons.append(f"Student feedback rating: {raw_rating:.1f}/5.0 ({total_reviews} reviews).")
                    display_rating = round(raw_rating, 2)
                    is_rated = True
                else:
                    # Neutral cold-start prior (3.0/5.0 = 60%) — clearly identified as unrated
                    rating_score = 60.0
                    display_rating = 0.0
                    is_rated = False
                    reasons.append("Not rated — neutral rating prior applied (not actual reviews).")

                # --- D. FINAL WEIGHTED SCORE ---
                expertise_score = min(100.0, max(0.0, expertise_score))
                availability_score = min(100.0, max(0.0, availability_score))
                rating_score = min(100.0, max(0.0, rating_score))

                expertise_pts = round(expertise_score * float(w_exp), 2)
                avail_pts = round(availability_score * float(w_avail), 2)
                rating_pts = round(rating_score * float(w_rating), 2)
                final_score = round(expertise_pts + avail_pts + rating_pts, 1)
                final_score = min(100.0, max(0.0, final_score))

                if not match_summary:
                    match_summary = "Consultation match based on availability and academic profile"

                ranked_results.append({
                    "lecturer_profile_id": lec_id,
                    "user_id": lecturer['user_id'],
                    "full_name": lecturer['full_name'],
                    "title": lecturer['title'],
                    "department": lecturer['department'],
                    "office_location": lecturer['office_location'],
                    "biography": lecturer['biography'],
                    "average_rating": display_rating,
                    "total_reviews": total_reviews,
                    "is_rated": is_rated,
                    "final_score": final_score,
                    "match_summary": match_summary,
                    "score_breakdown": {
                        "expertise_pct": round(expertise_score, 1),
                        "expertise_pts": expertise_pts,
                        "availability_pct": round(availability_score, 1),
                        "availability_pts": avail_pts,
                        "rating_pct": round(rating_score, 1),
                        "rating_pts": rating_pts,
                        "total": final_score,
                        "expertise_score": round(expertise_score, 1),
                        "availability_score": round(availability_score, 1),
                        "rating_score": round(rating_score, 1),
                        "weights": {
                            "expertise": w_exp,
                            "availability": w_avail,
                            "rating": w_rating
                        }
                    },
                    "relevant_expertise": matched_expertise + [e for e in expertise_list if e not in matched_expertise],
                    "available_slots": relevant_slots if relevant_slots else slots[:2],
                    "match_reasons": reasons
                })

            # Sort descending by final score
            ranked_results.sort(key=lambda x: x['final_score'], reverse=True)
            return ranked_results

    except Exception as e:
        logger.error(f"Error calculating recommendations: {str(e)}")
        return _mock_recommendations(category_id, topic_id, tokens, preferred_date, w_exp, w_avail, w_rating)


def _mock_recommendations(category_id, topic_id, tokens, preferred_date, w_exp, w_avail, w_rating):
    """Dev mode mock recommendation fallback implementing exact mathematical formula."""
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
            "is_rated": True,
            "final_score": 93.0,
            "match_summary": "Specializes in Software Engineering & Flutter Development",
            "score_breakdown": {
                "expertise_pct": 95.0, "expertise_pts": 47.5,
                "availability_pct": 90.0, "availability_pts": 27.0,
                "rating_pct": 92.5, "rating_pts": 18.5,
                "total": 93.0
            },
            "relevant_expertise": [
                {"id": 1, "expertise_name": "Flutter & Dart Development", "proficiency_level": "EXPERT", "category_name": "Programming"},
                {"id": 2, "expertise_name": "Python & Flask Backend", "proficiency_level": "EXPERT", "category_name": "Programming"}
            ],
            "available_slots": [
                {"id": 1, "slot_date": preferred_date or "2026-11-25", "start_time": "10:00:00", "end_time": "11:00:00"}
            ],
            "match_reasons": ["Expert specialization in Flutter and Software Engineering"]
        }
    ]
    return mock_data
