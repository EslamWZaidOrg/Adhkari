/// The governorates of Egypt, in the order they are usually listed: Cairo,
/// Giza, Alexandria, the Delta, the canal, Sinai, Upper Egypt, the Red Sea,
/// the New Valley and Matruh.
library;

/// A governorate, and the name its capital has in assets/cities.tsv.
typedef Governorate = ({String ar, String en, String capital});

const egyptCode = 'EGY';

const List<Governorate> governorates = [
  (ar: 'القاهرة', en: 'Cairo', capital: 'Cairo'),
  (ar: 'الجيزة', en: 'Giza', capital: 'Giza'),
  (ar: 'الإسكندرية', en: 'Alexandria', capital: 'Alexandria'),
  (ar: 'القليوبية', en: 'Qalyubia', capital: 'Benha'),
  (ar: 'المنوفية', en: 'Monufia', capital: 'Shibin el Kom'),
  (ar: 'الغربية', en: 'Gharbia', capital: 'Tanta'),
  (ar: 'الدقهلية', en: 'Dakahlia', capital: 'El Mansura'),
  (ar: 'الشرقية', en: 'Sharqia', capital: 'Zagazig'),
  (ar: 'البحيرة', en: 'Beheira', capital: 'Damanhûr'),
  (ar: 'كفر الشيخ', en: 'Kafr el Sheikh', capital: 'Kafr el Sheikh'),
  (ar: 'دمياط', en: 'Damietta', capital: 'Dumyat'),
  (ar: 'بورسعيد', en: 'Port Said', capital: 'Bur Said'),
  (ar: 'الإسماعيلية', en: 'Ismailia', capital: 'Ismaïlia'),
  (ar: 'السويس', en: 'Suez', capital: 'Suez'),
  (ar: 'شمال سيناء', en: 'North Sinai', capital: 'El Arish'),
  (ar: 'جنوب سيناء', en: 'South Sinai', capital: 'El Tur'),
  (ar: 'الفيوم', en: 'Faiyum', capital: 'El Faiyum'),
  (ar: 'بني سويف', en: 'Beni Suef', capital: 'Beni Suef'),
  (ar: 'المنيا', en: 'Minya', capital: 'El Minya'),
  (ar: 'أسيوط', en: 'Asyut', capital: 'Asyut'),
  (ar: 'سوهاج', en: 'Sohag', capital: 'Sohag'),
  (ar: 'قنا', en: 'Qena', capital: 'Qena'),
  (ar: 'الأقصر', en: 'Luxor', capital: 'Luxor'),
  (ar: 'أسوان', en: 'Aswan', capital: 'Aswan'),
  (ar: 'البحر الأحمر', en: 'Red Sea', capital: 'Hurghada'),
  (ar: 'الوادي الجديد', en: 'New Valley', capital: 'El Kharga'),
  (ar: 'مطروح', en: 'Matruh', capital: 'Matruh'),
];
