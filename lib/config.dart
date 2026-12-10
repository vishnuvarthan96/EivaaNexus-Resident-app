/// Where the app finds EivaaNexus. Change it at build time without touching the code:
///   flutter build apk --dart-define=EIVAA_URL=https://your-server/your-folder
const String eivaaUrl = String.fromEnvironment('EIVAA_URL', defaultValue: 'https://www.ivatechnos.in/dev1EivaaNexus');

/// The version shown in the app and sent to the server, so the service desk can see which version a phone runs.
const String appVersion = '1.0.0';
