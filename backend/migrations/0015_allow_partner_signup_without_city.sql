-- Keep signup available in countries where the service-city directory is not
-- configured yet. Partners can request a service city later.
ALTER TABLE public.partners ALTER COLUMN city_id DROP NOT NULL;
