class RouteModel {
  final String routeId;
  final String routeName;
  final String origin;
  final String destination;
  final double distance;

  RouteModel({
    required this.routeId,
    required this.routeName,
    required this.origin,
    required this.destination,
    required this.distance,
  });

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    return RouteModel(
      routeId: json['routeId'],
      routeName: json['routeName'],
      origin: json['origin'],
      destination: json['destination'],
      distance: (json['distance'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'routeId': routeId,
      'routeName': routeName,
      'origin': origin,
      'destination': destination,
      'distance': distance,
    };
  }
}
