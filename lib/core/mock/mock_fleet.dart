import '../../shared/models/app_user.dart';
import '../utils/geo.dart';

/// SIMULATION ONLY. Sample registry used when `BH_DATA_SOURCE=mock`.
/// Positions are synthetic points at sea off the south coast of East Java;
/// they are not real vessel positions.
class MockVesselProfile {
  const MockVesselProfile({
    required this.deviceId,
    required this.name,
    required this.registrationNumber,
    required this.homePort,
    required this.ownerName,
    required this.base,
    required this.lastReportAgo,
    this.transmitsLive = true,
  });

  final String deviceId;
  final String name;
  final String registrationNumber;
  final String homePort;
  final String ownerName;
  final GeoPoint base;

  /// Age of the last seeded packet; drives the initial NORMAL/STALE/OFFLINE
  /// state.
  final Duration lastReportAgo;

  /// Whether the live simulation keeps sending packets for this vessel.
  final bool transmitsLive;
}

class MockGroundStationProfile {
  const MockGroundStationProfile(this.id, this.name, this.location);

  final String id;
  final String name;
  final GeoPoint location;
}

abstract final class MockFleet {
  static const vessels = [
    MockVesselProfile(
      deviceId: 'SHIP_001',
      name: 'KM Sinar Laut',
      registrationNumber: 'GT.5 No. 1021/Ppa',
      homePort: 'PPN Prigi',
      ownerName: 'Slamet Riyadi',
      base: GeoPoint(-8.5210, 111.7802),
      lastReportAgo: Duration(minutes: 38),
    ),
    MockVesselProfile(
      deviceId: 'SHIP_002',
      name: 'KM Bintang Samudra',
      registrationNumber: 'GT.6 No. 0874/Ppa',
      homePort: 'PPN Prigi',
      ownerName: 'Agus Santoso',
      base: GeoPoint(-8.6105, 111.9530),
      lastReportAgo: Duration(minutes: 74),
    ),
    MockVesselProfile(
      deviceId: 'SHIP_003',
      name: 'KM Harapan Jaya',
      registrationNumber: 'GT.4 No. 1310/Ppa',
      homePort: 'Pantai Popoh',
      ownerName: 'Suyanto',
      base: GeoPoint(-8.4720, 111.6215),
      lastReportAgo: Duration(hours: 3, minutes: 12),
      transmitsLive: false,
    ),
    MockVesselProfile(
      deviceId: 'SHIP_004',
      name: 'KM Mina Bahari',
      registrationNumber: 'GT.7 No. 0652/Ppa',
      homePort: 'PPN Prigi',
      ownerName: 'Bambang Hartono',
      base: GeoPoint(-8.7012, 112.1033),
      lastReportAgo: Duration(hours: 1, minutes: 50),
    ),
    MockVesselProfile(
      deviceId: 'SHIP_005',
      name: 'KM Rejeki Barokah',
      registrationNumber: 'GT.5 No. 0991/Pmg',
      homePort: 'PPP Pondokdadap',
      ownerName: 'Sutrisno',
      base: GeoPoint(-8.5821, 112.3504),
      lastReportAgo: Duration(minutes: 9),
    ),
    MockVesselProfile(
      deviceId: 'SHIP_006',
      name: 'KM Putra Nelayan',
      registrationNumber: 'GT.3 No. 1455/Pmg',
      homePort: 'PPP Pondokdadap',
      ownerName: 'Wahyudi',
      base: GeoPoint(-8.5530, 112.6218),
      lastReportAgo: Duration(hours: 9, minutes: 5),
      transmitsLive: false,
    ),
    MockVesselProfile(
      deviceId: 'SHIP_007',
      name: 'KM Segara Biru',
      registrationNumber: 'GT.6 No. 1102/Pmg',
      homePort: 'PPP Pondokdadap',
      ownerName: 'Hadi Purnomo',
      base: GeoPoint(-8.6604, 112.8011),
      lastReportAgo: Duration(minutes: 52),
    ),
    MockVesselProfile(
      deviceId: 'SHIP_008',
      name: 'KM Tunas Mandiri',
      registrationNumber: 'GT.4 No. 1288/Ppa',
      homePort: 'Pantai Popoh',
      ownerName: 'Joko Susilo',
      base: GeoPoint(-8.4231, 111.5120),
      lastReportAgo: Duration(minutes: 101),
    ),
  ];

  static const groundStations = [
    MockGroundStationProfile(
      'GS_PRIGI',
      'Prigi Ground Station',
      GeoPoint(-8.2851, 111.7290),
    ),
    MockGroundStationProfile(
      'GS_SENDANGBIRU',
      'Sendang Biru Ground Station',
      GeoPoint(-8.4330, 112.6830),
    ),
  ];

  static const emergencyVesselId = 'SHIP_004';

  /// Demo accounts. Password for all: [demoPassword].
  static const demoPassword = 'bluehorizon';
  static const users = [
    AppUser(
      id: 'usr-admin-01',
      name: 'Dimas Pratama',
      email: 'admin@bluehorizon.id',
      role: UserRole.administrator,
      organization: 'BlueHorizon Operations',
    ),
    AppUser(
      id: 'usr-ops-01',
      name: 'Rina Wulandari',
      email: 'operator@bluehorizon.id',
      role: UserRole.operator,
      organization: 'Prigi Ground Station',
    ),
    AppUser(
      id: 'usr-view-01',
      name: 'Andi Saputra',
      email: 'viewer@bluehorizon.id',
      role: UserRole.viewer,
      organization: 'Dinas Kelautan dan Perikanan',
    ),
  ];
}
