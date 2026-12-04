-- Country-aware service city directory for signup suggestions.
-- Existing pilot cities are in India; newly added cities must declare their ISO 3166-1 alpha-2 code.

ALTER TABLE cities
    ADD COLUMN country_code text NOT NULL DEFAULT 'IN';

ALTER TABLE cities
    ADD CONSTRAINT cities_country_code_format CHECK (country_code ~ '^[A-Z]{2}$');

CREATE INDEX cities_country_active_name_idx
    ON cities (country_code, name)
    WHERE is_active;
