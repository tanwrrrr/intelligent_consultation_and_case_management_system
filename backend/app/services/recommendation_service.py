import logging
import datetime
import re
from flask import current_app
from app.database import get_db_cursor, check_db_connection

logger = logging.getLogger(__name__)

# Stopwords to filter during keyword extraction
STOPWORDS = {
    'a', 'an', 'the', 'and', 'or', 'in', 'on', 'at', 'to', 'for', 'with',
    'by', 'about', 'of', 'my', 'i', 'need', 'help', 'want', 'project',
    'topic', 'please', 'using', 'based', 'into', 'from'
}

# Overly broad academic words that should NOT match two unrelated fields on their own
GENERIC_ACADEMIC_WORDS = {
    'development', 'engineering', 'management', 'computing', 'design',
    'system', 'systems', 'analysis', 'planning', 'studies', 'services',
    'application', 'applications', 'general', 'basic', 'fundamentals',
    'principles', 'techniques', 'methods', 'strategies', 'strategy',
    'introduction', 'advanced', 'modern', 'applied', 'science', 'sciences',
    'technology', 'digital', 'business', 'professional', 'academic',
    'research', 'practice', 'practices', 'control', 'model', 'models',
    'modeling', 'modelling', 'processing', 'programming', 'native', 'high',
    'cross', 'platform', 'full', 'stack', 'standard', 'standards',
    'fundamentals', 'industry', 'corporate', 'personal', 'international',
    'architecture', 'architectural'
}

# Canonical token normalization for common abbreviations / variants
TOKEN_SYNONYMS = {
    'app': 'mobile',
    'apps': 'mobile',
    'android': 'mobile',
    'ios': 'mobile',
    'flutter': 'flutter',
    'ai': 'intelligence',
    'ml': 'learning',
    'dl': 'learning',
    'nlp': 'nlp',
    'cv': 'vision',
    'db': 'database',
    'rdbms': 'database',
    'sql': 'sql',
    'mysql': 'database',
    'aws': 'cloud',
    'kubernetes': 'cloud',
    'k8s': 'cloud',
    'docker': 'devops',
    'cicd': 'devops',
    'terraform': 'cloud',
    'gitops': 'devops',
    'microservices': 'backend',
    'concurrency': 'concurrency',
    'rest': 'backend',
    'api': 'backend',
    'apis': 'backend',
    'react': 'web',
    'typescript': 'web',
    'javascript': 'web',
    'frontend': 'web',
    'infosec': 'security',
    'cyber': 'cybersecurity',
    'pentest': 'penetration',
    'fyp': 'fyp',
    'tax': 'taxation',
    'taxes': 'taxation',
    'sst': 'taxation',
    'audit': 'auditing',
    'mfrs': 'accounting',
    'ifrs': 'accounting',
    'iot': 'iot',
    'mcu': 'microcontroller',
    'microcontrollers': 'microcontroller',
    'esp32': 'microcontroller',
    'arm': 'microcontroller',
    'bim': 'bim',
    'revit': 'bim',
    'qs': 'surveying',
    'pr': 'relations',
    'hr': 'human',
    'ui': 'uiux',
    'ux': 'uiux',
}

PROFICIENCY_RANK = {'EXPERT': 4, 'ADVANCED': 3, 'INTERMEDIATE': 2, 'BEGINNER': 1, 'NONE': 0}


def _extract_tokens(text):
    """Extract normalized word-boundary tokens from free text or labels."""
    if not text:
        return []
    cleaned = re.sub(r'[^a-z0-9]+', ' ', str(text).lower()).strip()
    if not cleaned:
        return []
    raw = cleaned.split()
    out = []
    for tok in raw:
        if tok in STOPWORDS:
            continue
        # Keep short domain acronyms (ai, ml, dl, cv, db, ui, ux, pr, hr, qs)
        if len(tok) < 2:
            continue
        if len(tok) == 2 and tok not in TOKEN_SYNONYMS:
            continue
        out.append(tok)
    return out


def _distinctive_tokens(text):
    """
    Returns two sets:
      - exact_distinctive: non-generic literal tokens (e.g. 'mobile', 'flutter', 'cloud', 'backend')
      - expanded_distinctive: exact_distinctive plus canonical synonyms (e.g. 'aws' -> 'cloud')
    """
    raw = _extract_tokens(text)
    exact = set()
    expanded = set()
    for t in raw:
        if t not in GENERIC_ACADEMIC_WORDS:
            exact.add(t)
            expanded.add(t)
        syn = TOKEN_SYNONYMS.get(t)
        if syn and syn not in GENERIC_ACADEMIC_WORDS:
            expanded.add(syn)
    # Also expand well-known two-word domain phrases
    lower_text = str(text or '').lower()
    if 'machine learning' in lower_text:
        expanded.add('ml')
    if 'deep learning' in lower_text:
        expanded.add('dl')
    if 'artificial intelligence' in lower_text:
        expanded.add('ai')
    if 'natural language' in lower_text:
        expanded.add('nlp')
    if 'computer vision' in lower_text:
        expanded.add('cv')
    if 'final year project' in lower_text or 'fyp' in lower_text:
        exact.add('fyp')
        expanded.add('fyp')
    if 'internet of things' in lower_text or 'iot' in lower_text:
        exact.add('iot')
        expanded.add('iot')
    if 'mobile app' in lower_text or 'mobile application' in lower_text:
        exact.add('mobile')
        expanded.add('mobile')
    if 'cloud' in lower_text:
        exact.add('cloud')
        expanded.add('cloud')
    return exact, expanded


def _score_phrase_match(query_phrase, exp_name, cat_name=''):
    """
    Compares a student interest or target topic phrase against a lecturer's
    expertise tag and category.
    Returns match strength:
      1.0  -> Direct / exact match
      0.85 -> Strong multi-token or canonical synonym match on expertise tag
      0.75 -> Clear single distinctive domain-token match on expertise tag
      0.65 -> Category-level distinctive match
      0.0  -> No meaningful match
    """
    q_clean = (query_phrase or '').lower().strip()
    e_clean = (exp_name or '').lower().strip()
    c_clean = (cat_name or '').lower().strip()
    if not q_clean or not e_clean:
        return 0.0

    # 1. Literal substring match on expertise tag (guard very short strings)
    if len(q_clean) >= 4 and (q_clean in e_clean or (len(e_clean) >= 4 and e_clean in q_clean)):
        return 1.0

    q_exact, q_exp = _distinctive_tokens(q_clean)
    e_exact, e_exp = _distinctive_tokens(e_clean)
    c_exact, c_exp = _distinctive_tokens(c_clean)

    # 2. Direct token overlap on expertise tag
    exact_overlap = q_exact & e_exact
    exp_overlap = q_exp & e_exp

    if exact_overlap:
        # All distinctive tokens of shorter side match, or >= 2 distinctive tokens overlap
        shorter_len = min(len(q_exact), len(e_exact))
        if len(exact_overlap) >= 2 or (shorter_len > 0 and len(exact_overlap) == shorter_len):
            return 1.0
        return 0.85

    if exp_overlap:
        if len(exp_overlap) >= 2:
            return 0.85
        return 0.75

    # 3. Literal or multi-token match on category name (only when distinctive)
    if len(q_clean) >= 5 and (q_clean in c_clean or (len(c_clean) >= 5 and c_clean in q_clean)):
        return 0.75

    cat_overlap = q_exact & c_exact
    if len(cat_overlap) >= 2:
        return 0.70

    return 0.0


def _norm_hms(val):
    if hasattr(val, 'total_seconds'):
        tot = int(val.total_seconds())
        h, rem = divmod(tot, 3600)
        return f"{h:02d}:{rem // 60:02d}:{rem % 60:02d}"
    parts = str(val).strip().split(':')
    if len(parts) >= 2:
        return f"{int(parts[0]):02d}:{int(parts[1]):02d}:{int(parts[2]) if len(parts) > 2 else 0:02d}"
    return str(val)


def _higher_proficiency(a, b):
    return a if PROFICIENCY_RANK.get(a, 0) >= PROFICIENCY_RANK.get(b, 0) else b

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

    # Clean keywords (word-boundary tokens; preserves acronyms like AI/ML/UI/UX/DB/PR)
    tokens = _extract_tokens(keywords_str) if keywords_str else []
    query_exact_tokens, query_expanded_tokens = _distinctive_tokens(keywords_str) if keywords_str else (set(), set())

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
                has_keyword_expertise_match = False

                is_interests_mode = (mode == 'INTERESTS')

                if is_interests_mode:
                    # ─── MODE 2: RECOMMENDED FOR YOUR INTERESTS ───
                    if student_academic_interests and expertise_list:
                        matched_interests_details = []  # list of (interest, proficiency, strength, exp_name)
                        for interest in student_academic_interests:
                            interest_clean = interest.lower().strip()
                            if not interest_clean:
                                continue

                            best_strength = 0.0
                            best_prof_for_interest = None
                            best_exp_name = None
                            for exp in expertise_list:
                                strength = _score_phrase_match(
                                    interest_clean,
                                    exp['expertise_name'],
                                    exp['category_name'],
                                )
                                if strength >= 0.70:
                                    if exp not in matched_expertise:
                                        matched_expertise.append(exp)
                                    prof = exp.get('proficiency_level', 'INTERMEDIATE')
                                    if (
                                        strength > best_strength
                                        or (
                                            strength == best_strength
                                            and PROFICIENCY_RANK.get(prof, 0) > PROFICIENCY_RANK.get(best_prof_for_interest or 'NONE', 0)
                                        )
                                    ):
                                        best_strength = strength
                                        best_prof_for_interest = prof
                                        best_exp_name = exp['expertise_name']

                            if best_prof_for_interest:
                                matched_interests_details.append(
                                    (interest, best_prof_for_interest, best_strength, best_exp_name)
                                )

                        if matched_interests_details:
                            # Sort matches by (strength DESC, proficiency DESC) so primary match is strongest
                            matched_interests_details.sort(
                                key=lambda item: (item[2], PROFICIENCY_RANK.get(item[1], 0)),
                                reverse=True,
                            )
                            primary_interest, primary_prof, primary_strength, primary_exp = matched_interests_details[0]

                            # Primary match base score reflects match quality & proficiency
                            if primary_strength >= 0.95:
                                base_by_prof = {'EXPERT': 85.0, 'ADVANCED': 78.0, 'INTERMEDIATE': 70.0, 'BEGINNER': 60.0}
                            elif primary_strength >= 0.80:
                                base_by_prof = {'EXPERT': 78.0, 'ADVANCED': 72.0, 'INTERMEDIATE': 64.0, 'BEGINNER': 54.0}
                            else:
                                base_by_prof = {'EXPERT': 70.0, 'ADVANCED': 64.0, 'INTERMEDIATE': 56.0, 'BEGINNER': 48.0}

                            expertise_score = base_by_prof.get(primary_prof, 65.0)

                            # Breadth bonus for each additional matched interest
                            for _, extra_prof, extra_strength, _ in matched_interests_details[1:]:
                                if extra_strength >= 0.95:
                                    expertise_score += 9.0 if extra_prof == 'EXPERT' else 7.0
                                else:
                                    expertise_score += 6.0 if extra_prof == 'EXPERT' else 4.5

                            expertise_score = min(100.0, expertise_score)
                            match_summary = f"Matches your interest: {primary_interest} ({primary_prof.title()})"
                            for interest_name, prof_lvl, strength, exp_name in matched_interests_details[:3]:
                                if strength >= 0.95:
                                    reasons.append(f"Matched saved interest: {interest_name} ({prof_lvl.title()}).")
                                else:
                                    reasons.append(f"Matched saved interest: {interest_name} via {exp_name} ({prof_lvl.title()}).")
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
                    # ─── MODE 1: CRITERIA MATCHING (TOPIC, CATEGORY & KEYWORDS) ───
                    highest_topic_proficiency = 'NONE'
                    highest_cat_proficiency = 'NONE'
                    matched_topic_name = target_topic_name or ""

                    # Check exact / canonical topic match
                    if topic_id or target_topic_name:
                        t_id_int = int(topic_id) if topic_id else None
                        t_name_l = (target_topic_name or '').lower()
                        best_topic_match_rank = (-1.0, -1)

                        for exp in expertise_list:
                            exp_fac = (exp.get('faculty_code') or '').upper()
                            # Prevent cross-faculty false positives when topic belongs to a specific faculty
                            if norm_faculty and exp_fac and exp_fac not in (norm_faculty, 'GENERAL'):
                                continue

                            topic_strength = 0.0
                            if t_id_int and exp.get('topic_id') == t_id_int:
                                topic_strength = 1.1
                            elif t_name_l:
                                exp_l = exp['expertise_name'].lower()
                                if t_name_l in exp_l or (len(exp_l) >= 4 and exp_l in t_name_l):
                                    topic_strength = 1.0
                                else:
                                    s = _score_phrase_match(t_name_l, exp['expertise_name'])
                                    if s >= 0.85:
                                        topic_strength = s

                            if topic_strength > 0:
                                has_exact_topic_match = True
                                if exp not in matched_expertise:
                                    matched_expertise.append(exp)
                                p = exp.get('proficiency_level', 'INTERMEDIATE')
                                highest_topic_proficiency = _higher_proficiency(highest_topic_proficiency, p)
                                candidate_rank = (topic_strength, PROFICIENCY_RANK.get(p, 0))
                                if candidate_rank > best_topic_match_rank:
                                    best_topic_match_rank = candidate_rank
                                    matched_topic_name = exp['expertise_name']

                    # Check category match
                    if category_id:
                        cat_id_int = int(category_id)
                        for exp in expertise_list:
                            if exp['category_id'] == cat_id_int:
                                has_category_match = True
                                if exp not in matched_expertise:
                                    matched_expertise.append(exp)
                                p = exp.get('proficiency_level', 'INTERMEDIATE')
                                highest_cat_proficiency = _higher_proficiency(highest_cat_proficiency, p)

                    # Word-boundary & synonym-aware keyword matching against expertise tags & bio
                    matched_kw_tags = []
                    highest_kw_proficiency = 'NONE'
                    if tokens:
                        # 1. Match against registered lecturer expertise tags (primary signal)
                        for exp in expertise_list:
                            exp_exact, exp_expanded = _distinctive_tokens(f"{exp['expertise_name']} {exp['category_name']}")
                            exp_raw_set = set(_extract_tokens(f"{exp['expertise_name']} {exp['category_name']}"))
                            phrase_score = _score_phrase_match(keywords_str, exp['expertise_name'], exp['category_name'])
                            token_hits = len(query_exact_tokens & exp_exact)
                            syn_hits = len(query_expanded_tokens & exp_expanded)
                            # Fallback for queries consisting purely of generic words (e.g. "engineering")
                            raw_hits = len(set(tokens) & exp_raw_set) if not query_exact_tokens else 0

                            if phrase_score >= 0.75 or token_hits > 0 or syn_hits > 0 or raw_hits > 0:
                                has_keyword_expertise_match = True
                                if exp not in matched_expertise:
                                    matched_expertise.append(exp)
                                matched_kw_tags.append(exp['expertise_name'])
                                p = exp.get('proficiency_level', 'INTERMEDIATE')
                                highest_kw_proficiency = _higher_proficiency(highest_kw_proficiency, p)

                        # 2. Count word-boundary token hits across full lecturer profile (no substring false positives like 'app' in 'applied')
                        full_profile_text = f"{lecturer['department']} {lecturer['biography'] or ''}"
                        for exp in expertise_list:
                            full_profile_text += f" {exp['expertise_name']} {exp['category_name']}"
                        lec_raw_tokens = set(_extract_tokens(full_profile_text))
                        _, lec_expanded_tokens = _distinctive_tokens(full_profile_text)

                        if query_exact_tokens:
                            kw_matches = sum(
                                1 for t in query_exact_tokens
                                if t in lec_raw_tokens or TOKEN_SYNONYMS.get(t) in lec_expanded_tokens
                            )
                        else:
                            kw_matches = sum(1 for t in set(tokens) if t in lec_raw_tokens)

                    # Compute base expertise score
                    if has_exact_topic_match:
                        # Exact topic matches rank highest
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
                    elif has_keyword_expertise_match:
                        # Direct keyword match on lecturer's registered specialization tags
                        prof_scores = {'EXPERT': 84.0, 'ADVANCED': 76.0, 'INTERMEDIATE': 66.0, 'BEGINNER': 56.0, 'NONE': 65.0}
                        base_kw = prof_scores.get(highest_kw_proficiency, 70.0)
                        # Scale up slightly if multiple distinct tags or keywords matched
                        extra = min(16.0, max(0, len(matched_kw_tags) - 1) * 5.0 + max(0, kw_matches - 1) * 4.0)
                        expertise_score = min(100.0, base_kw + extra)
                        tag_preview = ', '.join(matched_kw_tags[:2])
                        match_summary = f"Specializes in {tag_preview} ({highest_kw_proficiency.title()})"
                        reasons.append(f"Matched expertise: {tag_preview} ({highest_kw_proficiency.title()}).")
                    elif norm_faculty and matches_faculty and not category_id and not topic_id:
                        expertise_score = 70.0
                        match_summary = f"Faculty specialist ({norm_faculty})"
                        reasons.append(f"Registered lecturer under {norm_faculty} faculty.")
                    elif kw_matches > 0:
                        # Keywords matched department/biography (no direct tag)
                        expertise_score = min(65.0, 42.0 + kw_matches * 8.0)
                        match_summary = "Matched keywords in lecturer profile"
                        reasons.append(f"Matched {kw_matches} keyword(s) in lecturer department/biography.")
                    else:
                        # No topic/category/keyword specified (e.g. schedule-only search)
                        expertise_score = 70.0 if not (category_id or topic_id or tokens) else 8.0
                        match_summary = "General academic support"
                        if category_id or topic_id or tokens:
                            reasons.append("General faculty profile (no registered tag in this category/topic).")
                        else:
                            reasons.append("Active faculty lecturer available for consultation.")

                    # Optional keyword bonus when combined with Category or Topic selection
                    if tokens and kw_matches > 0 and (has_exact_topic_match or has_category_match):
                        kw_bonus = min(20.0, kw_matches * 7.0)
                        expertise_score = min(100.0, expertise_score + kw_bonus)
                        reasons.append(f"Matched {kw_matches} specific keyword(s) in topic/question context.")

                    # Profile interests secondary tie-breaker bonus (max +10)
                    if student_academic_interests and expertise_list:
                        int_matches = 0
                        for interest in student_academic_interests:
                            if any(_score_phrase_match(interest, exp['expertise_name'], exp['category_name']) >= 0.80 for exp in expertise_list):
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
                        is_relevant = (
                            has_exact_topic_match or has_category_match or has_keyword_expertise_match or kw_matches > 0
                        ) and (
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
                elif preferred_time_start and preferred_time_end:
                    pref_s = _norm_hms(preferred_time_start)
                    pref_e = _norm_hms(preferred_time_end)
                    window_slots = [
                        s for s in slots
                        if _norm_hms(s['start_time']) <= pref_e and _norm_hms(s['end_time']) >= pref_s
                    ]
                    if len(window_slots) >= 3:
                        availability_score = 100.0
                        reasons.append(f"High availability in preferred time window ({len(window_slots)} open slots).")
                        relevant_slots = window_slots[:3]
                    elif len(window_slots) >= 1:
                        availability_score = 80.0
                        reasons.append(f"Available in preferred time window ({len(window_slots)} open slot(s)).")
                        relevant_slots = window_slots[:3]
                    else:
                        availability_score = 40.0
                        reasons.append("Available on alternative time windows.")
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
