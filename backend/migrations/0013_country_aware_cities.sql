-- Country-aware service city directory for signup suggestions.
-- Prepared only; the historical SQL migration state has not been checked remotely.

ALTER TABLE public.cities
    ADD COLUMN IF NOT EXISTS country_code text NOT NULL DEFAULT 'IN';

ALTER TABLE public.cities
    ADD CONSTRAINT cities_country_code_format CHECK (country_code ~ '^[A-Z]{2}$');

CREATE INDEX IF NOT EXISTS cities_country_active_name_idx
    ON public.cities (country_code, name)
    WHERE is_active;
