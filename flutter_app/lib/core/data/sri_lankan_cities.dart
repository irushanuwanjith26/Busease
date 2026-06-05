class SriLankanCity {
  final String name;
  final String province;
  final String? district;

  const SriLankanCity({
    required this.name,
    required this.province,
    this.district,
  });
}

class SriLankanCities {
  static const List<SriLankanCity> cities = [
    // Western Province
    SriLankanCity(name: 'Colombo', province: 'Western', district: 'Colombo'),
    SriLankanCity(name: 'Dehiwala-Mount Lavinia', province: 'Western', district: 'Colombo'),
    SriLankanCity(name: 'Moratuwa', province: 'Western', district: 'Colombo'),
    SriLankanCity(name: 'Sri Jayawardenepura Kotte', province: 'Western', district: 'Colombo'),
    SriLankanCity(name: 'Negombo', province: 'Western', district: 'Gampaha'),
    SriLankanCity(name: 'Gampaha', province: 'Western', district: 'Gampaha'),
    SriLankanCity(name: 'Ja-Ela', province: 'Western', district: 'Gampaha'),
    SriLankanCity(name: 'Katunayake', province: 'Western', district: 'Gampaha'),
    SriLankanCity(name: 'Wattala', province: 'Western', district: 'Gampaha'),
    SriLankanCity(name: 'Kalutara', province: 'Western', district: 'Kalutara'),
    SriLankanCity(name: 'Panadura', province: 'Western', district: 'Kalutara'),
    SriLankanCity(name: 'Horana', province: 'Western', district: 'Kalutara'),
    
    // Central Province
    SriLankanCity(name: 'Kandy', province: 'Central', district: 'Kandy'),
    SriLankanCity(name: 'Peradeniya', province: 'Central', district: 'Kandy'),
    SriLankanCity(name: 'Gampola', province: 'Central', district: 'Kandy'),
    SriLankanCity(name: 'Matale', province: 'Central', district: 'Matale'),
    SriLankanCity(name: 'Dambulla', province: 'Central', district: 'Matale'),
    SriLankanCity(name: 'Nuwara Eliya', province: 'Central', district: 'Nuwara Eliya'),
    SriLankanCity(name: 'Hatton', province: 'Central', district: 'Nuwara Eliya'),
    SriLankanCity(name: 'Nanu Oya', province: 'Central', district: 'Nuwara Eliya'),
    
    // Southern Province
    SriLankanCity(name: 'Galle', province: 'Southern', district: 'Galle'),
    SriLankanCity(name: 'Hikkaduwa', province: 'Southern', district: 'Galle'),
    SriLankanCity(name: 'Ambalangoda', province: 'Southern', district: 'Galle'),
    SriLankanCity(name: 'Matara', province: 'Southern', district: 'Matara'),
    SriLankanCity(name: 'Weligama', province: 'Southern', district: 'Matara'),
    SriLankanCity(name: 'Hambantota', province: 'Southern', district: 'Hambantota'),
    SriLankanCity(name: 'Tangalle', province: 'Southern', district: 'Hambantota'),
    
    // Northern Province
    SriLankanCity(name: 'Jaffna', province: 'Northern', district: 'Jaffna'),
    SriLankanCity(name: 'Point Pedro', province: 'Northern', district: 'Jaffna'),
    SriLankanCity(name: 'Chavakachcheri', province: 'Northern', district: 'Jaffna'),
    SriLankanCity(name: 'Vavuniya', province: 'Northern', district: 'Vavuniya'),
    SriLankanCity(name: 'Mannar', province: 'Northern', district: 'Mannar'),
    SriLankanCity(name: 'Kilinochchi', province: 'Northern', district: 'Kilinochchi'),
    SriLankanCity(name: 'Mullaitivu', province: 'Northern', district: 'Mullaitivu'),
    
    // Eastern Province
    SriLankanCity(name: 'Trincomalee', province: 'Eastern', district: 'Trincomalee'),
    SriLankanCity(name: 'Batticaloa', province: 'Eastern', district: 'Batticaloa'),
    SriLankanCity(name: 'Kalmunai', province: 'Eastern', district: 'Ampara'),
    SriLankanCity(name: 'Ampara', province: 'Eastern', district: 'Ampara'),
    
    // North Western Province
    SriLankanCity(name: 'Kurunegala', province: 'North Western', district: 'Kurunegala'),
    SriLankanCity(name: 'Kuliyapitiya', province: 'North Western', district: 'Kurunegala'),
    SriLankanCity(name: 'Puttalam', province: 'North Western', district: 'Puttalam'),
    SriLankanCity(name: 'Chilaw', province: 'North Western', district: 'Puttalam'),
    
    // North Central Province
    SriLankanCity(name: 'Anuradhapura', province: 'North Central', district: 'Anuradhapura'),
    SriLankanCity(name: 'Polonnaruwa', province: 'North Central', district: 'Polonnaruwa'),
    
    // Uva Province
    SriLankanCity(name: 'Badulla', province: 'Uva', district: 'Badulla'),
    SriLankanCity(name: 'Bandarawela', province: 'Uva', district: 'Badulla'),
    SriLankanCity(name: 'Ella', province: 'Uva', district: 'Badulla'),
    SriLankanCity(name: 'Haputale', province: 'Uva', district: 'Badulla'),
    SriLankanCity(name: 'Monaragala', province: 'Uva', district: 'Monaragala'),
    SriLankanCity(name: 'Wellawaya', province: 'Uva', district: 'Monaragala'),
    
    // Sabaragamuwa Province
    SriLankanCity(name: 'Ratnapura', province: 'Sabaragamuwa', district: 'Ratnapura'),
    SriLankanCity(name: 'Embilipitiya', province: 'Sabaragamuwa', district: 'Ratnapura'),
    SriLankanCity(name: 'Balangoda', province: 'Sabaragamuwa', district: 'Ratnapura'),
    SriLankanCity(name: 'Kegalle', province: 'Sabaragamuwa', district: 'Kegalle'),
    SriLankanCity(name: 'Mawanella', province: 'Sabaragamuwa', district: 'Kegalle'),
  ];

  /// Get all city names sorted alphabetically
  static List<String> getAllCityNames() {
    final names = cities.map((city) => city.name).toList();
    names.sort();
    return names;
  }

  /// Search cities by name (case-insensitive, partial match)
  static List<String> searchCities(String query) {
    if (query.isEmpty) return getAllCityNames();
    
    final lowerQuery = query.toLowerCase();
    return cities
        .where((city) => city.name.toLowerCase().contains(lowerQuery))
        .map((city) => city.name)
        .toList()
      ..sort();
  }

  /// Get cities by province
  static List<String> getCitiesByProvince(String province) {
    return cities
        .where((city) => city.province == province)
        .map((city) => city.name)
        .toList()
      ..sort();
  }
}
