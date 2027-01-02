bool hasRuntimeGtag() => false;

String? runtimeGtagId() => null;

void sendRuntimeGtagEvent(String name, Map<String, Object> params) {}

void setRuntimeGtagUserId(String? uid) {}

void setRuntimeGtagUserProperties(Map<String, String> props) {}

void setRuntimeGtagDisabled(bool disabled) {}

Map<String, String> readLandingUtmCookie() => const {};

String readWebReferrer() => '';

String readWebAnonId() => '';
