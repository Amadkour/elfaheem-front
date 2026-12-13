// Grade Cam: the web has no isolates, so the vision runs inline there (see grade_cam_vision_isolate.dart).
library;

import 'grade_cam_frames.dart';

GcVision createGcWorkerVision() => const GcRealVision();
