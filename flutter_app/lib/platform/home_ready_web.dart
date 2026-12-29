import 'package:web/web.dart' as web;

void notifyHomeReady() {
  web.window.dispatchEvent(web.Event('plush-home-ready'));
}
