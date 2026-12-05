-- ============================================================================
-- MAIKEDAH COMPLETE SUPABASE DATABASE SCHEMA
-- Run this ONCE in Supabase Dashboard -> SQL Editor
-- Includes: Tables, Indexes, RLS Policies, Storage Bucket, and All RPCs
-- After running this, you may optionally run seed.sql and sql/seed-trips.sql
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. CORE TABLES
-- ============================================================================

-- 1.1 Admin Users (Web Admin Dashboard)
CREATE TABLE IF NOT EXISTS public.admin_users_ak (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL UNIQUE,
    full_name TEXT,
    role TEXT NOT NULL DEFAULT 'pending'
        CHECK (role IN ('super_admin', 'org_admin', 'org_staff', 'pending')),
    avatar_url TEXT,
    phone TEXT,
    is_approved BOOLEAN NOT NULL DEFAULT false,
    organization_id UUID,
    organization_name TEXT,
    organization_type TEXT,
    parent_admin_id UUID REFERENCES public.admin_users_ak(id) ON DELETE CASCADE,
    approved_by UUID REFERENCES public.admin_users_ak(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    request_reason TEXT,
    last_login_at TIMESTAMPTZ,
    requested_at TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.2 Admin Activity Log
CREATE TABLE IF NOT EXISTS public.admin_activity_log_ak (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    admin_id UUID REFERENCES public.admin_users_ak(id) ON DELETE SET NULL,
    action TEXT NOT NULL,
    target_user_id UUID,
    details JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.3 Tourist Profiles (Shared with Mobile App)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    full_name TEXT,
    avatar_url TEXT,
    nationality TEXT,
    age INTEGER,
    preferences JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.4 Districts
CREATE TABLE IF NOT EXISTS public.districts (
    id TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
    name TEXT NOT NULL,
    name_ms TEXT,
    description TEXT,
    image_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.5 Places / Attractions
CREATE TABLE IF NOT EXISTS public.places (
    id TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
    name TEXT NOT NULL,
    name_ms TEXT,
    description TEXT,
    district_id TEXT NOT NULL REFERENCES public.districts(id) ON DELETE RESTRICT,
    category TEXT NOT NULL DEFAULT 'other'
        CHECK (category IN (
            'historical', 'nature', 'food', 'shopping', 'religious',
            'adventure', 'beach', 'cultural', 'entertainment', 'other'
        )),
    address TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    image_url TEXT,
    images TEXT[] DEFAULT '{}',
    opening_hours TEXT,
    entrance_fee NUMERIC(10, 2) DEFAULT 0,
    average_duration INTEGER,
    rating NUMERIC(3, 2) DEFAULT 0,
    popularity_score INTEGER DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT true,
    is_hidden_gem BOOLEAN DEFAULT false,
    contact_phone TEXT,
    contact_email TEXT,
    website TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.6 Accommodations
CREATE TABLE IF NOT EXISTS public.accommodations (
    id TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
    name TEXT NOT NULL,
    district_id TEXT NOT NULL REFERENCES public.districts(id) ON DELETE RESTRICT,
    type TEXT,
    image_path TEXT,
    address TEXT,
    latitude DOUBLE PRECISION NOT NULL DEFAULT 0,
    longitude DOUBLE PRECISION NOT NULL DEFAULT 0,
    price_per_night NUMERIC(10, 2),
    rating NUMERIC(3, 2),
    amenities TEXT[] DEFAULT '{}',
    contact_phone TEXT,
    contact_email TEXT,
    website_url TEXT,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.7 Travel Plans (Trips)
CREATE TABLE IF NOT EXISTS public.travel_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    title TEXT,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    districts TEXT DEFAULT '[]',
    attractions TEXT DEFAULT '{}',
    places TEXT[] DEFAULT '{}',
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('draft', 'planned', 'active', 'completed', 'cancelled', 'expired')),
    ai_suggestions TEXT DEFAULT '{}',
    budget TEXT DEFAULT '0',
    no_traveler INTEGER NOT NULL DEFAULT 1,
    visitor_segment TEXT DEFAULT 'Solo',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.8 Reviews
CREATE TABLE IF NOT EXISTS public.reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tourist_id UUID NOT NULL,
    attraction_id TEXT NOT NULL REFERENCES public.places(id) ON DELETE CASCADE,
    rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
    comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.9 Visits (Mobile Trip Check-ins & Surveys)
CREATE TABLE IF NOT EXISTS public.visits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_id UUID NOT NULL REFERENCES public.travel_plans(id) ON DELETE CASCADE,
    attraction_id TEXT REFERENCES public.places(id) ON DELETE SET NULL,
    place_name TEXT,
    place_category TEXT,
    place_image TEXT,
    day_number INTEGER DEFAULT 1,
    slot_index INTEGER DEFAULT 0,
    scheduled_start_time TIMESTAMPTZ,
    scheduled_end_time TIMESTAMPTZ,
    visit_date DATE,
    status TEXT DEFAULT 'pending',
    survey_status TEXT DEFAULT 'pending',
    actual_visited BOOLEAN,
    rating INTEGER CHECK (rating IS NULL OR (rating >= 1 AND rating <= 5)),
    feedback TEXT,
    survey_completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.10 Completed Trips (Analytics Warehouse)
CREATE TABLE IF NOT EXISTS public.completed_trips (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    original_trip_id UUID,
    user_id UUID,
    title TEXT NOT NULL,
    district_id TEXT REFERENCES public.districts(id) ON DELETE SET NULL,
    district_name TEXT,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    budget_planned NUMERIC(12, 2) DEFAULT 0,
    budget_actual NUMERIC(12, 2) DEFAULT 0,
    no_travelers INTEGER NOT NULL DEFAULT 1,
    traveler_type TEXT DEFAULT 'Solo',
    interests JSONB DEFAULT '[]'::jsonb,
    attractions JSONB DEFAULT '[]'::jsonb,
    total_places INTEGER DEFAULT 0,
    places_visited INTEGER DEFAULT 0,
    places_not_visited INTEGER DEFAULT 0,
    places_skipped INTEGER DEFAULT 0,
    completion_percentage NUMERIC(5, 2) DEFAULT 0,
    overall_rating NUMERIC(3, 2),
    trip_feedback TEXT,
    would_recommend BOOLEAN,
    origin_country TEXT,
    traveler_age INTEGER,
    user_nationality TEXT,
    user_age_at_trip INTEGER,
    trip_created_at TIMESTAMPTZ DEFAULT NOW(),
    completed_at TIMESTAMPTZ DEFAULT NOW(),
    completion_method TEXT DEFAULT 'auto',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 1.11 Generated Reports
CREATE TABLE IF NOT EXISTS public.generated_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    file_path TEXT,
    generated_by UUID REFERENCES public.admin_users_ak(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 2. INDEXES
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_admin_users_role ON public.admin_users_ak(role);
CREATE INDEX IF NOT EXISTS idx_admin_users_parent ON public.admin_users_ak(parent_admin_id);
CREATE INDEX IF NOT EXISTS idx_admin_activity_admin ON public.admin_activity_log_ak(admin_id);
CREATE INDEX IF NOT EXISTS idx_places_district ON public.places(district_id);
CREATE INDEX IF NOT EXISTS idx_places_category ON public.places(category);
CREATE INDEX IF NOT EXISTS idx_places_active ON public.places(is_active);
CREATE INDEX IF NOT EXISTS idx_accommodations_district ON public.accommodations(district_id);
CREATE INDEX IF NOT EXISTS idx_travel_plans_user ON public.travel_plans(user_id);
CREATE INDEX IF NOT EXISTS idx_travel_plans_status ON public.travel_plans(status);
CREATE INDEX IF NOT EXISTS idx_travel_plans_created ON public.travel_plans(created_at);
CREATE INDEX IF NOT EXISTS idx_reviews_attraction ON public.reviews(attraction_id);
CREATE INDEX IF NOT EXISTS idx_visits_trip ON public.visits(trip_id);
CREATE INDEX IF NOT EXISTS idx_completed_trips_district ON public.completed_trips(district_id);
CREATE INDEX IF NOT EXISTS idx_completed_trips_budget ON public.completed_trips(budget_planned);
CREATE INDEX IF NOT EXISTS idx_completed_trips_dates ON public.completed_trips(start_date, end_date);

-- ============================================================================
-- 3. RLS HELPER FUNCTIONS (SECURITY DEFINER to avoid recursive RLS checks)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_my_admin_role()
RETURNS TEXT AS $$
    SELECT role
    FROM public.admin_users_ak
    WHERE id = auth.uid() AND is_approved = true
    LIMIT 1;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.is_approved_admin()
RETURNS BOOLEAN AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.admin_users_ak
        WHERE id = auth.uid()
          AND is_approved = true
          AND role IN ('super_admin', 'org_admin', 'org_staff')
    );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.admin_users_ak
        WHERE id = auth.uid()
          AND is_approved = true
          AND role = 'super_admin'
    );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.is_admin_editor()
RETURNS BOOLEAN AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.admin_users_ak
        WHERE id = auth.uid()
          AND is_approved = true
          AND role IN ('super_admin', 'org_admin')
    );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.get_my_raw_admin_role()
RETURNS TEXT AS $$
    SELECT role FROM public.admin_users_ak WHERE id = auth.uid() LIMIT 1;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.get_my_admin_approved()
RETURNS BOOLEAN AS $$
    SELECT is_approved FROM public.admin_users_ak WHERE id = auth.uid() LIMIT 1;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.auth_user_exists(p_user_id UUID)
RETURNS BOOLEAN AS $$
    SELECT EXISTS (SELECT 1 FROM auth.users WHERE id = p_user_id);
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, auth;

GRANT EXECUTE ON FUNCTION public.get_my_admin_role() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_raw_admin_role() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_admin_approved() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_approved_admin() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin_editor() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auth_user_exists(UUID) TO anon, authenticated;

-- ============================================================================
-- 4. ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

ALTER TABLE public.admin_users_ak ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_activity_log_ak ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.districts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.places ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.accommodations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.travel_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.visits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.completed_trips ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.generated_reports ENABLE ROW LEVEL SECURITY;

-- ---- admin_users_ak ----
DROP POLICY IF EXISTS "admin_users_select" ON public.admin_users_ak;
CREATE POLICY "admin_users_select" ON public.admin_users_ak
    FOR SELECT USING (
        id = auth.uid()
        OR public.is_super_admin()
        OR parent_admin_id = auth.uid()
    );

-- Allows self-registration (works whether Supabase Email Confirmation is ON or OFF)
DROP POLICY IF EXISTS "admin_users_insert_pending" ON public.admin_users_ak;
CREATE POLICY "admin_users_insert_pending" ON public.admin_users_ak
    FOR INSERT TO anon, authenticated
    WITH CHECK (
        (
            role = 'pending'
            AND is_approved = false
            AND (auth.uid() = id OR public.auth_user_exists(id))
        )
        OR public.is_super_admin()
    );

DROP POLICY IF EXISTS "admin_users_update" ON public.admin_users_ak;
CREATE POLICY "admin_users_update" ON public.admin_users_ak
    FOR UPDATE TO authenticated
    USING (id = auth.uid() OR public.is_super_admin())
    WITH CHECK (
        public.is_super_admin()
        OR (
            id = auth.uid()
            AND role = public.get_my_raw_admin_role()
            AND is_approved = public.get_my_admin_approved()
        )
    );

DROP POLICY IF EXISTS "admin_users_delete" ON public.admin_users_ak;
CREATE POLICY "admin_users_delete" ON public.admin_users_ak
    FOR DELETE TO authenticated
    USING (
        public.is_super_admin()
        OR (parent_admin_id = auth.uid() AND role = 'org_staff')
    );

-- ---- admin_activity_log_ak ----
DROP POLICY IF EXISTS "admin_activity_select" ON public.admin_activity_log_ak;
CREATE POLICY "admin_activity_select" ON public.admin_activity_log_ak
    FOR SELECT TO authenticated
    USING (admin_id = auth.uid() OR public.is_super_admin());

DROP POLICY IF EXISTS "admin_activity_insert" ON public.admin_activity_log_ak;
CREATE POLICY "admin_activity_insert" ON public.admin_activity_log_ak
    FOR INSERT TO authenticated
    WITH CHECK (public.is_approved_admin());

-- ---- profiles ----
DROP POLICY IF EXISTS "profiles_select" ON public.profiles;
CREATE POLICY "profiles_select" ON public.profiles
    FOR SELECT TO authenticated
    USING (id = auth.uid() OR public.is_approved_admin());

DROP POLICY IF EXISTS "profiles_insert_own" ON public.profiles;
CREATE POLICY "profiles_insert_own" ON public.profiles
    FOR INSERT TO authenticated
    WITH CHECK (id = auth.uid());

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own" ON public.profiles
    FOR UPDATE TO authenticated
    USING (id = auth.uid());

-- ---- districts (public read, admin write) ----
DROP POLICY IF EXISTS "districts_select_all" ON public.districts;
CREATE POLICY "districts_select_all" ON public.districts
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "districts_admin_write" ON public.districts;
CREATE POLICY "districts_admin_write" ON public.districts
    FOR ALL TO authenticated
    USING (public.is_admin_editor())
    WITH CHECK (public.is_admin_editor());

-- ---- places (public read, admin write) ----
DROP POLICY IF EXISTS "places_select_all" ON public.places;
CREATE POLICY "places_select_all" ON public.places
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "places_admin_write" ON public.places;
CREATE POLICY "places_admin_write" ON public.places
    FOR ALL TO authenticated
    USING (public.is_admin_editor())
    WITH CHECK (public.is_admin_editor());

-- ---- accommodations (public read, admin write) ----
DROP POLICY IF EXISTS "accommodations_select_all" ON public.accommodations;
CREATE POLICY "accommodations_select_all" ON public.accommodations
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "accommodations_admin_write" ON public.accommodations;
CREATE POLICY "accommodations_admin_write" ON public.accommodations
    FOR ALL TO authenticated
    USING (public.is_admin_editor())
    WITH CHECK (public.is_admin_editor());

-- ---- travel_plans ----
DROP POLICY IF EXISTS "travel_plans_select" ON public.travel_plans;
CREATE POLICY "travel_plans_select" ON public.travel_plans
    FOR SELECT TO authenticated
    USING (user_id = auth.uid() OR public.is_approved_admin());

DROP POLICY IF EXISTS "travel_plans_insert" ON public.travel_plans;
CREATE POLICY "travel_plans_insert" ON public.travel_plans
    FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid() OR public.is_admin_editor());

DROP POLICY IF EXISTS "travel_plans_update" ON public.travel_plans;
CREATE POLICY "travel_plans_update" ON public.travel_plans
    FOR UPDATE TO authenticated
    USING (user_id = auth.uid() OR public.is_admin_editor());

DROP POLICY IF EXISTS "travel_plans_delete" ON public.travel_plans;
CREATE POLICY "travel_plans_delete" ON public.travel_plans
    FOR DELETE TO authenticated
    USING (user_id = auth.uid() OR public.is_admin_editor());

-- ---- reviews ----
DROP POLICY IF EXISTS "reviews_select_all" ON public.reviews;
CREATE POLICY "reviews_select_all" ON public.reviews
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "reviews_write_own" ON public.reviews;
CREATE POLICY "reviews_write_own" ON public.reviews
    FOR ALL TO authenticated
    USING (tourist_id = auth.uid() OR public.is_admin_editor())
    WITH CHECK (tourist_id = auth.uid() OR public.is_admin_editor());

-- ---- visits ----
DROP POLICY IF EXISTS "visits_access" ON public.visits;
CREATE POLICY "visits_access" ON public.visits
    FOR ALL TO authenticated
    USING (
        public.is_approved_admin()
        OR EXISTS (
            SELECT 1 FROM public.travel_plans tp
            WHERE tp.id = visits.trip_id AND tp.user_id = auth.uid()
        )
    )
    WITH CHECK (
        public.is_approved_admin()
        OR EXISTS (
            SELECT 1 FROM public.travel_plans tp
            WHERE tp.id = visits.trip_id AND tp.user_id = auth.uid()
        )
    );

-- ---- completed_trips ----
DROP POLICY IF EXISTS "completed_trips_select" ON public.completed_trips;
CREATE POLICY "completed_trips_select" ON public.completed_trips
    FOR SELECT TO authenticated
    USING (user_id = auth.uid() OR public.is_approved_admin());

DROP POLICY IF EXISTS "completed_trips_write" ON public.completed_trips;
CREATE POLICY "completed_trips_write" ON public.completed_trips
    FOR ALL TO authenticated
    USING (user_id = auth.uid() OR public.is_admin_editor())
    WITH CHECK (user_id = auth.uid() OR public.is_admin_editor());

-- ---- generated_reports ----
DROP POLICY IF EXISTS "generated_reports_admin" ON public.generated_reports;
CREATE POLICY "generated_reports_admin" ON public.generated_reports
    FOR ALL TO authenticated
    USING (public.is_approved_admin())
    WITH CHECK (public.is_approved_admin());

-- ============================================================================
-- 5. STORAGE BUCKET ('images') & POLICIES
-- ============================================================================

INSERT INTO storage.buckets (id, name, public)
VALUES ('images', 'images', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "images_public_read" ON storage.objects;
CREATE POLICY "images_public_read" ON storage.objects
    FOR SELECT USING (bucket_id = 'images');

DROP POLICY IF EXISTS "images_authenticated_upload" ON storage.objects;
CREATE POLICY "images_authenticated_upload" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'images');

DROP POLICY IF EXISTS "images_authenticated_update" ON storage.objects;
CREATE POLICY "images_authenticated_update" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'images');

DROP POLICY IF EXISTS "images_authenticated_delete" ON storage.objects;
CREATE POLICY "images_authenticated_delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'images');

-- ============================================================================
-- 6. ADMIN MANAGEMENT RPCs
-- ============================================================================

CREATE OR REPLACE FUNCTION public.invite_staff_member(
    p_user_id UUID,
    p_email TEXT,
    p_full_name TEXT,
    p_parent_admin_id UUID,
    p_organization_id UUID DEFAULT NULL,
    p_organization_name TEXT DEFAULT NULL
)
RETURNS JSON AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.admin_users_ak
        WHERE id = p_parent_admin_id
          AND is_approved = true
          AND role IN ('super_admin', 'org_admin')
    ) THEN
        RETURN json_build_object('success', false, 'error', 'Unauthorized inviter');
    END IF;

    INSERT INTO public.admin_users_ak (
        id,
        email,
        full_name,
        role,
        is_approved,
        parent_admin_id,
        organization_id,
        organization_name,
        approved_by,
        approved_at,
        created_at,
        updated_at
    ) VALUES (
        p_user_id,
        p_email,
        p_full_name,
        'org_staff',
        true,
        p_parent_admin_id,
        p_organization_id,
        p_organization_name,
        p_parent_admin_id,
        NOW(),
        NOW(),
        NOW()
    );

    INSERT INTO public.admin_activity_log_ak (admin_id, action, target_user_id, details)
    VALUES (
        p_parent_admin_id,
        'invite_staff',
        p_user_id,
        jsonb_build_object('email', p_email, 'full_name', p_full_name)
    );

    RETURN json_build_object('success', true);
EXCEPTION WHEN OTHERS THEN
    RETURN json_build_object('success', false, 'error', SQLERRM);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

GRANT EXECUTE ON FUNCTION public.invite_staff_member(UUID, TEXT, TEXT, UUID, UUID, TEXT)
    TO authenticated, service_role;

-- ============================================================================
-- 7. ANALYTICS RPCs (Unified with optional date filtering)
-- ============================================================================

-- 7.1 Dashboard KPIs
CREATE OR REPLACE FUNCTION public.get_dashboard_kpis(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
BEGIN
    RETURN (
        SELECT json_build_object(
            'trips', COUNT(*),
            'tourists', COALESCE(SUM(no_travelers), 0),
            'budget', COALESCE(ROUND(AVG(budget_actual), 0), 0),
            'rating', COALESCE(ROUND(AVG(overall_rating)::numeric, 1), 0),
            'duration', COALESCE(ROUND(AVG((end_date - start_date))::numeric, 1), 0),
            'top_destination', COALESCE(
                (SELECT d.name
                 FROM public.districts d
                 JOIN public.completed_trips ct2 ON ct2.district_id = d.id
                 WHERE (p_start_date IS NULL OR ct2.start_date >= p_start_date)
                   AND (p_end_date IS NULL OR ct2.start_date <= p_end_date)
                 GROUP BY d.name
                 ORDER BY COUNT(*) DESC
                 LIMIT 1),
                'N/A'
            ),
            'top_visits', COALESCE(
                (SELECT COUNT(*)::int
                 FROM public.completed_trips ct3
                 WHERE (p_start_date IS NULL OR ct3.start_date >= p_start_date)
                   AND (p_end_date IS NULL OR ct3.start_date <= p_end_date)
                   AND ct3.district_id = (
                       SELECT ct4.district_id
                       FROM public.completed_trips ct4
                       WHERE ct4.district_id IS NOT NULL
                         AND (p_start_date IS NULL OR ct4.start_date >= p_start_date)
                         AND (p_end_date IS NULL OR ct4.start_date <= p_end_date)
                       GROUP BY ct4.district_id
                       ORDER BY COUNT(*) DESC
                       LIMIT 1
                   )),
                0
            )
        )
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.2 Financial Analytics
CREATE OR REPLACE FUNCTION public.get_financial_analytics(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
BEGIN
    RETURN (
        SELECT json_build_object(
            'avg_planned', COALESCE(ROUND(AVG(budget_planned), 0), 0),
            'avg_actual', COALESCE(ROUND(AVG(budget_actual), 0), 0),
            'deviation', COALESCE(
                ROUND(
                    CASE WHEN AVG(budget_planned) > 0
                    THEN ((AVG(budget_actual) - AVG(budget_planned)) / AVG(budget_planned) * 100)
                    ELSE 0 END,
                    1
                ), 0
            ),
            'total_revenue_estimated', COALESCE(SUM(budget_actual), 0)
        )
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.3 Demographics Analytics
CREATE OR REPLACE FUNCTION public.get_demographics_analytics()
RETURNS JSON AS $$
DECLARE
    nat_json JSON;
    seg_json JSON;
    age_json JSON;
BEGIN
    SELECT json_agg(t) INTO nat_json FROM (
        SELECT COALESCE(origin_country, user_nationality, 'Unknown') AS name, COUNT(*) AS value
        FROM public.completed_trips
        GROUP BY 1
        ORDER BY value DESC
    ) t;

    SELECT json_agg(t) INTO seg_json FROM (
        SELECT COALESCE(traveler_type, 'Unspecified') AS name, COUNT(*) AS value
        FROM public.completed_trips
        GROUP BY 1
        ORDER BY value DESC
    ) t;

    SELECT json_agg(t) INTO age_json FROM (
        SELECT
            CASE
                WHEN COALESCE(traveler_age, user_age_at_trip) BETWEEN 18 AND 24 THEN '18-24'
                WHEN COALESCE(traveler_age, user_age_at_trip) BETWEEN 25 AND 34 THEN '25-34'
                WHEN COALESCE(traveler_age, user_age_at_trip) BETWEEN 35 AND 44 THEN '35-44'
                ELSE '45+'
            END AS range,
            COUNT(*) AS count
        FROM public.completed_trips
        WHERE COALESCE(traveler_age, user_age_at_trip) IS NOT NULL
        GROUP BY range
        ORDER BY range
    ) t;

    RETURN json_build_object(
        'nationalities', COALESCE(nat_json, '[]'::json),
        'segments', COALESCE(seg_json, '[]'::json),
        'ages', COALESCE(age_json, '[]'::json)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.4 Top Interests
CREATE OR REPLACE FUNCTION public.get_top_interests(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS TABLE (name TEXT, count BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT
        interest::TEXT AS name,
        COUNT(*)::BIGINT AS count
    FROM public.completed_trips ct,
         jsonb_array_elements_text(COALESCE(ct.interests, '[]'::jsonb)) AS interest
    WHERE (p_start_date IS NULL OR ct.start_date >= p_start_date)
      AND (p_end_date IS NULL OR ct.start_date <= p_end_date)
    GROUP BY interest
    ORDER BY count DESC
    LIMIT 10;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.5 Behavior Analytics
CREATE OR REPLACE FUNCTION public.get_behavior_analytics(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
BEGIN
    RETURN (
        SELECT json_build_object(
            'completion_rate', COALESCE(ROUND(AVG(completion_percentage)::numeric, 1), 0),
            'skip_rate', COALESCE(
                ROUND(
                    CASE WHEN SUM(GREATEST(total_places, 1)) > 0
                    THEN (SUM(COALESCE(places_skipped, 0))::numeric / SUM(GREATEST(total_places, 1))::numeric) * 100
                    ELSE 0 END,
                    1
                ), 0
            ),
            'avg_attractions_per_trip', COALESCE(
                ROUND(AVG(
                    CASE
                        WHEN jsonb_typeof(attractions) = 'array' THEN jsonb_array_length(attractions)
                        ELSE COALESCE(total_places, 0)
                    END
                )::numeric, 1), 0
            )
        )
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.6 Advanced Stats
CREATE OR REPLACE FUNCTION public.get_advanced_stats()
RETURNS JSON AS $$
DECLARE
    budget_dist JSON;
    spending_by_type JSON;
    completion_stats JSON;
BEGIN
    SELECT json_agg(t) INTO budget_dist FROM (
        SELECT
            CASE
                WHEN budget_planned < 500 THEN 'Budget (<500)'
                WHEN budget_planned BETWEEN 500 AND 2000 THEN 'Standard'
                ELSE 'Luxury (>2000)'
            END AS category,
            COUNT(*) AS count
        FROM public.completed_trips
        WHERE budget_planned IS NOT NULL
        GROUP BY 1
    ) t;

    SELECT json_agg(t) INTO spending_by_type FROM (
        SELECT
            COALESCE(traveler_type, 'Unknown') AS type,
            ROUND(AVG(budget_planned), 0) AS avg_spend
        FROM public.completed_trips
        GROUP BY traveler_type
        ORDER BY avg_spend DESC
    ) t;

    SELECT json_build_object(
        'avg_completion', COALESCE(ROUND(AVG(completion_percentage)::numeric, 1), 0),
        'total_skipped', COALESCE(SUM(places_skipped), 0)
    ) INTO completion_stats FROM public.completed_trips;

    RETURN json_build_object(
        'budget_distribution', COALESCE(budget_dist, '[]'::json),
        'spending_power', COALESCE(spending_by_type, '[]'::json),
        'intensity', completion_stats
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.7 Trip Trends
CREATE OR REPLACE FUNCTION public.get_trip_trends(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS TABLE (name TEXT, trips BIGINT, tourists BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT
        TO_CHAR(DATE_TRUNC('month', ct.start_date), 'Mon')::TEXT AS name,
        COUNT(*)::BIGINT AS trips,
        COALESCE(SUM(ct.no_travelers), 0)::BIGINT AS tourists
    FROM public.completed_trips ct
    WHERE (p_start_date IS NULL OR ct.start_date >= p_start_date)
      AND (p_end_date IS NULL OR ct.start_date <= p_end_date)
    GROUP BY DATE_TRUNC('month', ct.start_date)
    ORDER BY DATE_TRUNC('month', ct.start_date);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.8 Visitor Segments
CREATE OR REPLACE FUNCTION public.get_visitor_segments(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS TABLE (segment TEXT, count BIGINT, percentage NUMERIC) AS $$
BEGIN
    RETURN QUERY
    WITH segment_counts AS (
        SELECT
            COALESCE(traveler_type, 'Other') AS s,
            COUNT(*) AS c
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY 1
    ),
    total AS (
        SELECT COALESCE(SUM(c), 0) AS t FROM segment_counts
    )
    SELECT
        s::TEXT AS segment,
        c::BIGINT AS count,
        CASE WHEN total.t > 0 THEN ROUND((c::NUMERIC / total.t::NUMERIC) * 100, 1) ELSE 0 END AS percentage
    FROM segment_counts, total
    ORDER BY c DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.9 Popular Places Chart
CREATE OR REPLACE FUNCTION public.get_places_chart(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS TABLE (name TEXT, visits BIGINT, rating NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT
        p.name::TEXT,
        COALESCE(p.popularity_score, 0)::BIGINT AS visits,
        COALESCE(p.rating, 0)::NUMERIC AS rating
    FROM public.places p
    WHERE p.is_active = true
    ORDER BY p.popularity_score DESC NULLS LAST
    LIMIT 10;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.10 Budget Scatter
CREATE OR REPLACE FUNCTION public.get_budget_scatter()
RETURNS TABLE (days INT, budget DECIMAL, segment TEXT) AS $$
BEGIN
    RETURN QUERY
    SELECT
        GREATEST((end_date - start_date), 1)::INT AS days,
        COALESCE(budget_planned, 0)::DECIMAL AS budget,
        COALESCE(traveler_type, 'Unknown')::TEXT AS segment
    FROM public.completed_trips
    WHERE start_date IS NOT NULL AND end_date IS NOT NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.11 District Stats
CREATE OR REPLACE FUNCTION public.get_district_stats(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS TABLE (
    district_name TEXT,
    visit_count BIGINT,
    total_planned NUMERIC,
    total_spent NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        d.name::TEXT AS district_name,
        COUNT(*)::BIGINT AS visit_count,
        COALESCE(SUM(ct.budget_planned), 0)::NUMERIC AS total_planned,
        COALESCE(SUM(ct.budget_actual), 0)::NUMERIC AS total_spent
    FROM public.completed_trips ct
    JOIN public.districts d ON d.id = ct.district_id
    WHERE (p_start_date IS NULL OR ct.start_date >= p_start_date)
      AND (p_end_date IS NULL OR ct.start_date <= p_end_date)
    GROUP BY d.name
    ORDER BY visit_count DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.12 Budget Tiers
CREATE OR REPLACE FUNCTION public.get_budget_tiers()
RETURNS TABLE (tier TEXT, count BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT
        CASE
            WHEN budget_planned < 500 THEN 'Budget (<500)'
            WHEN budget_planned BETWEEN 500 AND 2000 THEN 'Standard'
            ELSE 'Luxury (>2000)'
        END::TEXT AS tier,
        COUNT(*)::BIGINT AS count
    FROM public.completed_trips
    WHERE budget_planned IS NOT NULL
    GROUP BY tier;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.13 Trip Pace
CREATE OR REPLACE FUNCTION public.get_trip_pace()
RETURNS TABLE (pace_type TEXT, count BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT
        CASE
            WHEN jsonb_typeof(attractions) = 'array' AND jsonb_array_length(attractions) <= 3 THEN 'Relaxed (1-3)'
            WHEN jsonb_typeof(attractions) = 'array' AND jsonb_array_length(attractions) <= 6 THEN 'Moderate (4-6)'
            ELSE 'Intense (7+)'
        END::TEXT AS pace_type,
        COUNT(*)::BIGINT AS count
    FROM public.completed_trips
    WHERE attractions IS NOT NULL
    GROUP BY pace_type;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.14 Interest Categories
CREATE OR REPLACE FUNCTION public.get_interest_categories()
RETURNS TABLE (category TEXT, count BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT
        p.category::TEXT AS category,
        COUNT(*)::BIGINT AS count
    FROM public.places p
    WHERE p.is_active = true
    GROUP BY p.category
    ORDER BY count DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.15 Hidden Gems
CREATE OR REPLACE FUNCTION public.get_hidden_gems()
RETURNS JSON AS $$
DECLARE
    total_count BIGINT;
    hidden_count BIGINT;
BEGIN
    SELECT COUNT(*), COUNT(*) FILTER (WHERE is_hidden_gem = true)
    INTO total_count, hidden_count
    FROM public.places
    WHERE is_active = true;

    RETURN json_build_object(
        'total', COALESCE(total_count, 0),
        'hidden', COALESCE(hidden_count, 0),
        'percentage', CASE WHEN total_count > 0 THEN ROUND((hidden_count::NUMERIC / total_count::NUMERIC) * 100, 1) ELSE 0 END
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.16 Safe Insights (Psychographic Engine)
CREATE OR REPLACE FUNCTION public.get_safe_insights(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
DECLARE
    traveler_dna JSON;
    value_matrix JSON;
    interest_map JSON;
BEGIN
    SELECT json_agg(t) INTO traveler_dna FROM (
        SELECT COALESCE(traveler_type, 'Unspecified') AS name, COUNT(*) AS value
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY traveler_type
    ) t;

    SELECT json_agg(t) INTO value_matrix FROM (
        SELECT budget_planned AS x, overall_rating AS y, COALESCE(title, 'Trip') AS label
        FROM public.completed_trips
        WHERE budget_planned IS NOT NULL AND overall_rating IS NOT NULL
          AND (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
    ) t;

    SELECT json_agg(t) INTO interest_map FROM (
        SELECT value AS name, COUNT(*) AS value
        FROM public.completed_trips,
             jsonb_array_elements_text(COALESCE(interests, '[]'::jsonb)) AS value
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY value
        ORDER BY value DESC
        LIMIT 6
    ) t;

    RETURN json_build_object(
        'traveler_dna', COALESCE(traveler_dna, '[]'::json),
        'value_matrix', COALESCE(value_matrix, '[]'::json),
        'interest_map', COALESCE(interest_map, '[]'::json)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.17 Operational Insights
CREATE OR REPLACE FUNCTION public.get_operational_insights(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
DECLARE
    lead_time_stats JSON;
    district_revenue JSON;
    budget_discipline JSON;
    weekly_traffic JSON;
BEGIN
    SELECT json_agg(t) INTO lead_time_stats FROM (
        SELECT
            CASE
                WHEN (start_date - created_at::date) <= 3 THEN 'Last Minute (<3 Days)'
                WHEN (start_date - created_at::date) BETWEEN 4 AND 14 THEN 'Standard (1-2 Weeks)'
                ELSE 'Planned (>2 Weeks)'
            END AS category,
            COUNT(*) AS count
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY category
    ) t;

    SELECT json_agg(t) INTO district_revenue FROM (
        SELECT
            COALESCE(d.name, 'Unknown') AS district,
            COALESCE(d.name, 'Unknown') AS name,
            SUM(COALESCE(ct.budget_actual, 0)) AS total_revenue,
            SUM(COALESCE(ct.budget_actual, 0)) AS total,
            COUNT(*) AS trips
        FROM public.completed_trips ct
        LEFT JOIN public.districts d ON d.id = ct.district_id
        WHERE (p_start_date IS NULL OR ct.start_date >= p_start_date)
          AND (p_end_date IS NULL OR ct.start_date <= p_end_date)
        GROUP BY d.name
        HAVING SUM(COALESCE(ct.budget_actual, 0)) > 0
        ORDER BY total_revenue DESC
        LIMIT 5
    ) t;

    SELECT json_agg(t) INTO budget_discipline FROM (
        SELECT
            COALESCE(d.name, 'Unknown') AS district,
            ROUND(AVG(
                CASE WHEN budget_planned > 0
                THEN ((budget_actual - budget_planned) / budget_planned) * 100
                ELSE 0 END
            )::numeric, 1) AS deviation_percent
        FROM public.completed_trips ct
        LEFT JOIN public.districts d ON d.id = ct.district_id
        WHERE (p_start_date IS NULL OR ct.start_date >= p_start_date)
          AND (p_end_date IS NULL OR ct.start_date <= p_end_date)
        GROUP BY d.name
    ) t;

    SELECT json_agg(t) INTO weekly_traffic FROM (
        SELECT
            TRIM(TO_CHAR(start_date, 'Dy')) AS day_name,
            COUNT(*) AS visits,
            EXTRACT(ISODOW FROM start_date) AS day_num
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY day_name, day_num
        ORDER BY day_num ASC
    ) t;

    RETURN json_build_object(
        'lead_time', COALESCE(lead_time_stats, '[]'::json),
        'revenue', COALESCE(district_revenue, '[]'::json),
        'discipline', COALESCE(budget_discipline, '[]'::json),
        'traffic', COALESCE(weekly_traffic, '[]'::json)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.18 Missing Insights (Behavioral Engine)
CREATE OR REPLACE FUNCTION public.get_missing_insights(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
DECLARE
    planning_realism JSON;
    intensity_gauge JSON;
BEGIN
    SELECT json_agg(t) INTO planning_realism FROM (
        SELECT
            CASE
                WHEN (budget_actual - budget_planned) > 200 THEN 'Under-Budgeted (Shock)'
                WHEN (budget_actual - budget_planned) < -200 THEN 'Over-Budgeted (Safe)'
                ELSE 'Realistic (±RM200)'
            END AS status,
            COUNT(*) AS count
        FROM public.completed_trips
        WHERE budget_planned IS NOT NULL AND budget_actual IS NOT NULL
          AND (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY status
    ) t;

    SELECT json_build_object(
        'avg_completion', COALESCE(ROUND(AVG(COALESCE(completion_percentage, 0))::numeric, 1), 0),
        'total_skipped', COALESCE(SUM(COALESCE(places_skipped, 0)), 0)
    ) INTO intensity_gauge
    FROM public.completed_trips
    WHERE (p_start_date IS NULL OR start_date >= p_start_date)
      AND (p_end_date IS NULL OR start_date <= p_end_date);

    RETURN json_build_object(
        'realism', COALESCE(planning_realism, '[]'::json),
        'intensity', COALESCE(intensity_gauge, '{"avg_completion":0,"total_skipped":0}'::json)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.19 Growth Metrics
CREATE OR REPLACE FUNCTION public.get_growth_metrics(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
DECLARE
    revenue_momentum JSON;
    traffic_matrix JSON;
    quality_trend JSON;
BEGIN
    SELECT json_agg(t) INTO revenue_momentum FROM (
        SELECT
            to_char(end_date, 'Mon DD') AS date,
            SUM(budget_actual) OVER (ORDER BY end_date) AS cumulative_revenue
        FROM public.completed_trips
        WHERE budget_actual IS NOT NULL
          AND (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        ORDER BY end_date ASC
    ) t;

    SELECT json_agg(t) INTO traffic_matrix FROM (
        SELECT
            TRIM(to_char(created_at, 'Dy')) AS day,
            EXTRACT(HOUR FROM created_at) AS hour,
            COUNT(*) AS intensity
        FROM public.completed_trips
        WHERE (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY day, hour
        ORDER BY intensity DESC
        LIMIT 20
    ) t;

    SELECT json_agg(t) INTO quality_trend FROM (
        SELECT
            to_char(end_date, 'Mon DD') AS date,
            ROUND(AVG(overall_rating)::numeric, 1) AS rating
        FROM public.completed_trips
        WHERE overall_rating IS NOT NULL
          AND (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY date, end_date
        ORDER BY end_date ASC
    ) t;

    RETURN json_build_object(
        'momentum', COALESCE(revenue_momentum, '[]'::json),
        'heatmap', COALESCE(traffic_matrix, '[]'::json),
        'quality', COALESCE(quality_trend, '[]'::json)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.20 Nationality Stats
CREATE OR REPLACE FUNCTION public.get_nationality_stats(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL
)
RETURNS JSON AS $$
DECLARE
    nationality_data JSON;
BEGIN
    SELECT json_agg(t) INTO nationality_data FROM (
        SELECT COALESCE(origin_country, user_nationality) AS country, COUNT(*) AS visitors
        FROM public.completed_trips
        WHERE COALESCE(origin_country, user_nationality) IS NOT NULL
          AND (p_start_date IS NULL OR start_date >= p_start_date)
          AND (p_end_date IS NULL OR start_date <= p_end_date)
        GROUP BY 1
        ORDER BY visitors DESC
    ) t;
    RETURN COALESCE(nationality_data, '[]'::json);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 7.21 User Stats (Age Groups & Completion)
CREATE OR REPLACE FUNCTION public.get_user_stats()
RETURNS JSON AS $$
DECLARE
    age_stats JSON;
    completion_stats JSON;
BEGIN
    SELECT json_agg(t) INTO age_stats FROM (
        SELECT
            CASE
                WHEN COALESCE(traveler_age, user_age_at_trip) BETWEEN 18 AND 24 THEN '18-24'
                WHEN COALESCE(traveler_age, user_age_at_trip) BETWEEN 25 AND 34 THEN '25-34'
                WHEN COALESCE(traveler_age, user_age_at_trip) BETWEEN 35 AND 44 THEN '35-44'
                ELSE '45+'
            END AS range,
            COUNT(*) AS count
        FROM public.completed_trips
        WHERE COALESCE(traveler_age, user_age_at_trip) IS NOT NULL
        GROUP BY range
        ORDER BY range
    ) t;

    SELECT json_agg(t) INTO completion_stats FROM (
        SELECT
            CASE
                WHEN completion_percentage >= 100 THEN 'Perfect (100%)'
                WHEN completion_percentage >= 80 THEN 'High (80-99%)'
                WHEN completion_percentage >= 50 THEN 'Medium (50-79%)'
                ELSE 'Low (<50%)'
            END AS status,
            COUNT(*) AS count
        FROM public.completed_trips
        WHERE completion_percentage IS NOT NULL
        GROUP BY status
        ORDER BY count DESC
    ) t;

    RETURN json_build_object(
        'ages', COALESCE(age_stats, '[]'::json),
        'completion', COALESCE(completion_stats, '[]'::json)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- ============================================================================
-- 8. GRANT EXECUTE ON ANALYTICS FUNCTIONS
-- ============================================================================

GRANT EXECUTE ON FUNCTION public.get_dashboard_kpis(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_financial_analytics(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_demographics_analytics() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_top_interests(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_behavior_analytics(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_advanced_stats() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_trip_trends(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_visitor_segments(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_places_chart(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_budget_scatter() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_district_stats(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_budget_tiers() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_trip_pace() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_interest_categories() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_hidden_gems() TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_safe_insights(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_operational_insights(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_missing_insights(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_growth_metrics(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_nationality_stats(DATE, DATE) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_user_stats() TO anon, authenticated, service_role;

-- Reload PostgREST schema cache
NOTIFY pgrst, 'reload schema';
