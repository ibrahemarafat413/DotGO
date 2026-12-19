/// The fixed list of Amman areas behind the "Choose Area" screen (mockup p.37).
/// Trips store the area id, so search is a fast equality query.
class Area {
  const Area(this.id, this.name, this.subtitle, this.lat, this.lng, {this.popular = false});

  final String id;
  final String name;
  final String subtitle;
  final double lat;
  final double lng;
  final bool popular;
}

const kAreas = <Area>[
  Area('abdali', 'Abdali', 'Downtown · High demand', 31.9632, 35.9106, popular: true),
  Area('shmeisani', 'Shmeisani', 'Business district', 31.9717, 35.8997, popular: true),
  Area('7th-circle', '7th Circle', 'West Amman', 31.9569, 35.8573, popular: true),
  Area('sweifieh', 'Sweifieh', 'Commercial hub', 31.9571, 35.8631, popular: true),
  Area('university-st', 'University St.', 'University of Jordan', 32.0139, 35.8727, popular: true),
  Area('dabouq', 'Dabouq', 'North-west Amman', 31.9903, 35.8148, popular: true),
  Area('asu', 'Applied Science University', 'Shafa Badran', 32.0406, 35.9003),
  Area('downtown', 'Downtown (Al-Balad)', 'Old city', 31.9515, 35.9349),
  Area('jabal-amman', 'Jabal Amman', 'Rainbow St. · 1st–3rd Circle', 31.9510, 35.9210),
  Area('jabal-hussein', 'Jabal Al-Hussein', 'Central Amman', 31.9690, 35.9180),
  Area('khalda', 'Khalda', 'West Amman', 31.9930, 35.8480),
  Area('tlaa-ali', "Tla' Al-Ali", 'North-west Amman', 31.9960, 35.8650),
  Area('jubeiha', 'Jubeiha', 'North Amman', 32.0250, 35.8700),
  Area('sports-city', 'Sports City', 'Al-Madina Al-Riyadiya', 31.9850, 35.8990),
  Area('tabarbour', 'Tabarbour', 'North-east Amman', 32.0010, 35.9370),
  Area('marj-al-hamam', 'Marj Al-Hamam', 'South Amman', 31.8960, 35.8370),
  Area('abu-nseir', 'Abu Nseir', 'North Amman', 32.0560, 35.8780),
  Area('marka', 'Marka', 'East Amman', 31.9810, 35.9900),
  Area('airport-rd', 'Airport Road', 'South Amman', 31.8700, 35.8900),
  Area('zarqa', 'Zarqa', 'Zarqa city', 32.0728, 36.0880),
];

Area? areaById(String id) {
  for (final a in kAreas) {
    if (a.id == id) return a;
  }
  return null;
}
