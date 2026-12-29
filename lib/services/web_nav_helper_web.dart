import 'package:web/web.dart' as web;

void redirectToLogout() {
  web.window.location.assign('/api/logout');
}
