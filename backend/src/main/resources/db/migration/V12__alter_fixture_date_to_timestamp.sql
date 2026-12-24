ALTER TABLE public.fixture
    ALTER COLUMN date TYPE TIMESTAMP(6)
    USING NULLIF(TRIM(date), '')::timestamp(6);
