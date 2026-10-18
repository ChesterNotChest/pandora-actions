import 'package:http/http.dart' as http;

/// Browser trust remains entirely under the browser's control.
http.Client createTransportClient() => http.Client();
