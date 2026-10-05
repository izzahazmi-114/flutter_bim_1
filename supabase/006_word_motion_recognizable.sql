-- The Word camera mode now uses a moving-sign model trained on the BIM-SIGN
-- Pose dataset (ml/models/word_motion, 107 words). Mark which
-- dictionary words it can recognise; others stay in Dictionary/Learn only.
-- Run once in Supabase → SQL Editor (again whenever the word model changes).
update public.signs
set recognizable = (label in (
  'ABANG', 'ADA', 'ADIK LELAKI', 'ADIK PEREMPUAN', 'AIR', 'AMBIL', 'ANAK', 'ANAK LELAKI', 'ANAK PEREMPUAN', 'APA', 'APA KHABAR', 'ARAH', 'ASSALAMUALAIKUM', 'AWAK', 'AYAH', 'BACA', 'BAGAIMANA', 'BAHASA ISYARAT', 'BAIK', 'BAPA SAUDARA', 'BAS', 'BAWA', 'BELAJAR', 'BELI', 'BERAPA', 'BERJALAN', 'BERLARI', 'BILA', 'BOLA', 'BOLEH', 'BOMBA', 'BUANG', 'BUAT', 'CUACA', 'CURI', 'DAPAT', 'DARI', 'DATUK', 'DUIT', 'EMAK', 'EMAK SAUDARA', 'ESOK', 'GAMBAR', 'HARI', 'HI', 'HILANG HABIS', 'HOSPITAL', 'HUJAN', 'JAHAT', 'JALAN', 'JAM', 'JANGAN', 'JUMPA', 'KACAU', 'KAFETARIA', 'KAKAK', 'KEDAI', 'KELUARGA', 'KERETA', 'KERETAPI', 'KESAKITAN', 'KHABAR BAIK', 'LELAKI', 'LEMAK', 'LUPA', 'MAIN', 'MAKAN', 'MANA', 'MARAH', 'MARI', 'MASA', 'MASALAH', 'MINUM', 'MOHON', 'NAMA', 'NASI', 'NASI LEMAK', 'NENEK', 'PANAS', 'PANDAI', 'PAYUNG', 'PEN', 'PENSIL', 'PEREMPUAN', 'PERGI', 'PERLAHAN', 'PINJAM', 'POLIS', 'PUKUL', 'RIBUT', 'SAMPAI', 'SAUDARA', 'SAYA', 'SEJUK', 'SEKOLAH', 'SELAMAT PAGI', 'SIAPA', 'SUDAH', 'SUKA', 'TANDAS', 'TANYA', 'TEH TARIK', 'TEKSI', 'TERIMA KASIH', 'TIDUR', 'TOLONG', 'WAALAIKUMUSSALAM'
))
where category = 'word';
