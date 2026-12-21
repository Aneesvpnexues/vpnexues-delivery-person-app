-- Add Salem, Tamil Nadu to the India service-city directory.
-- City suggestions are enabled; hub operations require separately configured hubs.

INSERT INTO cities (name, state, country_code)
VALUES ('Salem', 'Tamil Nadu', 'IN')
ON CONFLICT (name) DO NOTHING;
