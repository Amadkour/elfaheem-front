// lib/features/live/room/widgets/live_camera_ask.dart
//
// "اطلب منه فتح الكاميرا" (Tea1Live): the host's app sends one reliable packet on topic `cam_ask` to that person only;
// their room asks them and opens the camera after a yes. Nothing opens by itself, and a packet counts only from a host
// the server set up (room.dart `_onCameraAsk`). An older app drops the unknown topic.
library;

import 'dart:convert';

const kLiveCameraAskTopic = 'cam_ask';

List<int> liveCameraAskPacket() => utf8.encode(jsonEncode({'type': 'cam_ask'}));
