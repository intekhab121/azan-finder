/// Optional Google Maps Platform configuration.
/// Pass `--dart-define=GOOGLE_MAPS_API_KEY=AIzaSy...` at build time so keys are
/// never committed to source control. When empty, the app uses free multi-mirror
/// OpenStreetMap Overpass + Photon + OSRM services.
class MapsConfig {
  MapsConfig._();

  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: '',
  );

  static bool get hasGoogleKey => googleMapsApiKey.trim().isNotEmpty;
}
