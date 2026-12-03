-- Development sample providers around central Tashkent.
INSERT INTO doctors (full_name, specialization, clinic_name, address, city, latitude, longitude, rating, reviews_count, experience_years, consultation_price, languages, online_available) VALUES
('Dr. Karimov',  'Pediatrics', 'MedCenter',     'Amir Temur 12',  'Tashkent', 41.3111, 69.2797, 4.9, 428, 12, 150000, 'uz,ru,en', TRUE),
('Dr. Ahmedova', 'Pediatrics', 'KidsCare',      'Navoi 45',       'Tashkent', 41.3150, 69.2480, 4.8, 311,  9, 140000, 'uz,ru',    TRUE),
('Dr. Smith',    'Cardiology', 'HeartClinic',   'Mustaqillik 7',  'Tashkent', 41.2995, 69.2401, 4.7, 205, 15, 250000, 'ru,en',    FALSE),
('Dr. Rakhimov', 'Dermatology','SkinLab',       'Bunyodkor 30',   'Tashkent', 41.2850, 69.2030, 4.6, 164,  8, 180000, 'uz,ru,en', TRUE),
('Dr. Ivanova',  'Therapy',    'Family Doctor', 'Shota Rustaveli 3','Tashkent',41.2780, 69.2700, 4.8, 390, 18, 120000, 'ru,uz',    TRUE);
