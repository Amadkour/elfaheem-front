// ─────────────────────────────────────────────────────────────────────────────
// course_form_provider.dart
//
// Scoped provider — wrap with ChangeNotifierProvider inside the route so it
// is created fresh on push and disposed automatically on pop.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter_education_app/core/app_market.dart';
import 'dart:developer';

import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/base_provider.dart';
import 'package:flutter_education_app/features/courses/course_scope.dart' show modeCourseScopeQuery;
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart'
    show AppCurrency, AppCurrencyX, CourseStatus, CourseStatusX;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show RoadmapDraft;
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/core/edu/edu_countries.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// PendingSchedule  — a locally-added weekly appointment for a course that
// doesn't exist on the server yet (CREATE mode). Kept separate from
// [CourseSchedule] so we don't need to know its full constructor shape;
// it's only ever sent to the API via day/startTime/endTime strings.
// ─────────────────────────────────────────────────────────────────────────────

class PendingSchedule {
  final String day;
  final String startTime;
  final String endTime;

  const PendingSchedule({
    required this.day,
    required this.startTime,
    required this.endTime,
  });
}

/// Kill switch of home visits (track F): off = the "I go to the student" places are not offered.
const String kHomeVisitsFeature = 'courses.home_visits';

/// Home visits are off: their own switch, or seats by request (a home visit is always a request).
bool homeVisitsOff() => AppConfig.disableList.contains(kHomeVisitsFeature) || seatRequestsOff();

/// One place's own prices (`mode_prices.center` / `.home`): yearly, six months, monthly; null or 0 = that plan is not
/// offered there. Sent whole: the server replaces the row.
class PlacePrice {
  const PlacePrice({this.fees, this.priceMonthly, this.priceSixMonths});

  final double? fees, priceMonthly, priceSixMonths;

  /// Null for a missing / empty set (the place uses the base price).
  static PlacePrice? fromJson(Object? raw) {
    if (raw is! Map) return null;
    double? n(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    final p = PlacePrice(fees: n(raw['fees']), priceMonthly: n(raw['price_monthly']), priceSixMonths: n(raw['price_six_months']));
    return p.isEmpty ? null : p;
  }

  bool get isEmpty => fees == null && priceMonthly == null && priceSixMonths == null;

  Map<String, dynamic> toJson() => {'fees': fees, 'price_monthly': priceMonthly, 'price_six_months': priceSixMonths};
}

// ─────────────────────────────────────────────────────────────────────────────
// CourseFormState  (immutable value object)
// ─────────────────────────────────────────────────────────────────────────────

class CourseFormState {
  final List<CourseSchedule> schedules;
  final List<String> certificates;
  final List<String> tools;
  final List<String> prerequisites;

  const CourseFormState({
    this.schedules = const [],
    this.certificates = const [],
    this.tools = const [],
    this.prerequisites = const [],
  });

  CourseFormState copyWith({
    List<CourseSchedule>? schedules,
    List<String>? certificates,
    List<String>? tools,
    List<String>? prerequisites,
  }) => CourseFormState(
    schedules: schedules ?? this.schedules,
    certificates: certificates ?? this.certificates,
    tools: tools ?? this.tools,
    prerequisites: prerequisites ?? this.prerequisites,
  );

  bool get isEmpty =>
      schedules.isEmpty &&
          certificates.isEmpty &&
          tools.isEmpty &&
          prerequisites.isEmpty;
}

class CourseFormProvider extends BaseProvider {
  final ApiClient _api;

  CourseFormProvider({ApiClient? api}) : _api = api ?? ApiClient();

  // ── Dropdown state ───────────────────────────────────────────────────────

  List<Map<String, dynamic>> specializations = [];
  Map<String, dynamic>? selectedSpecialization;

  final List<Map<String, String>> teachingTypes = const [
    {'text': 'live'},
    {'text': 'recorded'},
    {'text': 'both'},
  ];
  Map<String, dynamic>? selectedTeachingType;

  /// How a remote course is taught: live, recorded or both (the packages' modes follow it).
  String get teachingType => '${selectedTeachingType?['text'] ?? 'both'}';

  void setTeachingType(String type) {
    selectedTeachingType = teachingTypes.firstWhere((t) => t['text'] == type, orElse: () => teachingTypes[2]);
    _setupDirty = true;
    notifyListeners();
  }

  /// The modes a package of this course may use, as the server derives them (PLAN decision 2).
  List<String> get packageModes => [
        if (deliveryMode != 'online') 'in_person',
        if (deliveryMode != 'in_person' && teachingType != 'recorded') 'live',
        if (deliveryMode != 'in_person' && teachingType != 'live') 'recorded',
      ];

  /// The in-person places a package may use: center | home.
  List<String> get packagePlaces => [
        if (offersCenter) 'center',
        if (offersHome) 'home',
      ];

  // ── Default plan students see first: 0 yearly · 1 six months · 2 monthly ──
  int defaultPlanIndex = 0;

  void onChangeDefaultPlan(int index) {
    defaultPlanIndex = index;
    notifyListeners();
  }

  // ── Currency state ───────────────────────────────────────────────────────
  // Starts in the market's currency (AppMarket); restored from the course's own currency in UPDATE mode.
  AppCurrency selectedCurrency = AppCurrencyX.market;

  /// The teacher picked the currency by hand: the country's default no longer replaces it.
  bool _currencyChosen = false;

  void onChangeCurrency(AppCurrency currency) {
    _currencyChosen = true;
    selectedCurrency = currency;
    _listsChanged = true;
    notifyListeners();
  }

  // ── Next courses (ORDERED roadmap) / recommended courses ─────────────────
  // Populated from the teacher's own other courses (GET /my-courses), since
  // both fields may only reference courses this teacher owns.

  List<Map<String, dynamic>> otherCourses = [];

  /// Ordered — index 0 is step 1 of the roadmap, index 1 is step 2, etc.
  List<Map<String, dynamic>> selectedNextCourses = [];

  /// The course's level and topic words (D-120): content signals of the recommendations.
  String? level;
  List<String> tags = [];

  /// Editing a personal course of a personal account: its next courses live in the course's Path tab, so the
  /// form neither shows nor sends them (a save would undo what the Path tab changed meanwhile).
  bool nextCoursesInPath = false;

  void setLevel(String? value) {
    level = value;
    notifyListeners();
  }

  /// Adds a topic word (same rules as the Path editor); false when nothing was added.
  bool addTag(String raw) {
    final d = RoadmapDraft(tags: tags);
    if (!d.addTag(raw)) return false;
    tags = d.tags;
    notifyListeners();
    return true;
  }

  void removeTag(String tag) {
    tags = [...tags]..remove(tag);
    notifyListeners();
  }

  /// The Path editor saved the course's level / topic words meanwhile: the form takes them over, so its own save
  /// does not undo them.
  void applyRoadmap(String? newLevel, List<String> newTags) {
    level = newLevel;
    tags = [...newTags];
    notifyListeners();
  }
  Set<int> selectedRecommendedCourseIds = {};

  // ── Who it's for / Where (D-1314) ────────────────────────────────────────
  List<CourseTarget> targets = [];
  int? subjectId;

  /// online | in_person | both.
  String deliveryMode = 'online';

  /// course | subject | quran (D-1343, home v2). Sent with every create / update; once the course has students the
  /// server refuses a change TO or FROM quran (409 `program_kind_locked`), so the form locks those then
  /// ([programKindLocked]); course <-> subject stays free.
  String programKind = 'course';

  // ── Seats by request (server 0227, lib/features/courses/seats/) ───────────
  bool joinByRequest = false;
  int? capacityOnline, capacityInPerson;

  /// The save was stopped for want of a seat count (the wizard's check, or 422 `capacity_in_person_required` from an
  /// older server).
  bool seatsMissing = false;

  /// The teacher changed the seats block: only then an update sends its fields.
  bool _seatsDirty = false;

  // ── Places, place prices, acceptance and weekly meetings (track F, server 0235) ─────────────────────────────
  /// Where an in-person class happens: `center` (students come to me), `home` (I visit the student) or `both`. A
  /// course without it (an old one) reads `center`.
  String inPersonPlace = 'center';
  int? capacityHome;

  /// The course is sold by package (the wizard's packages flow): "in person" says only HOW, each package says WHERE
  /// (centre or the student's home) with its own price, so the form neither asks for nor sends a place, a place
  /// price or home seats (D-2480; the server derives `in_person_place` from the packages).
  bool soldByPackage = false;

  /// A request takes a free seat at once (a booking) instead of waiting for the teacher; never for a home visit.
  bool seatAutoAccept = false;

  /// Each weekly time of the course owns one recurring meeting (FB2). A new course starts on it (the recommended
  /// choice); an edit keeps what the course says.
  bool autoMeetings = true;
  bool _autoMeetingsStored = false;

  /// D-3100: this course keeps the weekly-times card (and its auto meetings). Decided ONCE when the form opens
  /// ([initCreate] / [initUpdate]) and never re-read from the live list, so deleting the last saved row mid-edit keeps
  /// the card and its add button: a course with no packages flow at all (packages switched off, an organization
  /// course: nothing else can hold its times), or an edit of a course not sold by package that had saved times.
  bool keepsSchedule = false;

  /// Per mode: the teacher chose "a set number" (true) or "no limit". Only remote has the choice: the centre and home
  /// visits always take a set number (D-2470).
  final Map<String, bool> seatLimited = {'online': false, 'in_person': true, 'home': true};

  /// A place's own prices (`center`, `home`): null = the course's base price.
  final Map<String, PlacePrice?> modePrices = {'center': null, 'home': null};

  /// Bumped when the course's stored places / prices arrive, so fields that keep their own controllers reload.
  int deliveryLoads = 0;

  bool get inPerson => deliveryMode != 'online';
  bool get offersCenter => inPerson && inPersonPlace != 'home';
  bool get offersHome => inPerson && inPersonPlace != 'center';

  /// The seat modes the course offers: `online`, `in_person` (the centre), `home`.
  List<String> get offeredSeatModes => [
        if (deliveryMode != 'in_person') 'online',
        if (offersCenter) 'in_person',
        if (offersHome) 'home',
      ];

  /// The places that get their own price row: every in-person place, but only when the course has more than one way
  /// to attend (remote and in person, or the centre and home visits); one place alone is the base price.
  List<String> get priceRowPlaces {
    final places = [if (offersCenter) 'center', if (offersHome) 'home'];
    return deliveryMode == 'both' || places.length > 1 ? places : const [];
  }

  /// Seats by request are on: switched on, or forced by the place. An in-person course always has its available seats
  /// (D-2470), and a set in-person number turns requests on at the server (0235); a home visit is always a request.
  bool get seatsOn => joinByRequest || inPerson;

  int? seatCapacity(String mode) => switch (mode) {
        'in_person' => capacityInPerson,
        'home' => capacityHome,
        _ => capacityOnline,
      };

  /// An in-person course without its available seats («العدد المتاح», D-2470): the centre's and the home visits' number
  /// are required for every place the course offers, with the seat requests' kill switch on or off (remote: empty = no
  /// limit, on the price step).
  bool get seatsInPersonMissing => offeredSeatModes.any((m) => m != 'online' && seatCapacity(m) == null);

  void setJoinByRequest(bool v) {
    joinByRequest = v;
    _seatsDirty = true;
    seatsMissing = false;
    notifyListeners();
  }

  void setSeatCapacity(String mode, int? seats) {
    if (mode == 'in_person') {
      capacityInPerson = seats;
    } else if (mode == 'home') {
      capacityHome = seats;
    } else {
      capacityOnline = seats;
    }
    _seatsDirty = true;
    notifyListeners();
  }

  /// "No limit" clears the mode's number; "a set number" waits for one.
  void setSeatLimited(String mode, bool limited) {
    seatLimited[mode] = limited;
    if (!limited) {
      if (mode == 'in_person') {
        capacityInPerson = null;
      } else if (mode == 'home') {
        capacityHome = null;
      } else {
        capacityOnline = null;
      }
    }
    _seatsDirty = true;
    seatsMissing = false;
    notifyListeners();
  }

  void setSeatAutoAccept(bool v) {
    seatAutoAccept = v;
    _seatsDirty = true;
    notifyListeners();
  }

  void setInPersonPlace(String place) {
    if (place == inPersonPlace) return;
    inPersonPlace = place;
    _seatsDirty = true;
    _setupTouch();
  }

  /// [price] null = the base price ("Same as the base price" on).
  void setModePrice(String place, PlacePrice? price) {
    modePrices[place] = price;
    _setupDirty = true;
    notifyListeners();
  }

  void setAutoMeetings(bool v) {
    if (v == autoMeetings) return;
    autoMeetings = v;
    _setupTouch();
  }

  /// The places, prices, seats and meetings of a course payload (`in_person_place`, `capacity_home`,
  /// `seat_auto_accept`, `auto_meetings`, `mode_prices`); an older server sends none of them and the defaults stay.
  void _applyDelivery(Map<String, dynamic> j) {
    final place = '${j['in_person_place'] ?? ''}';
    inPersonPlace = const ['center', 'home', 'both'].contains(place) ? place : 'center';
    if (!_seatsDirty) {
      final home = j['capacity_home'];
      capacityHome = home is num ? home.toInt() : null;
      seatAutoAccept = j['seat_auto_accept'] == true;
      seatLimited['online'] = capacityOnline != null;
      seatLimited['in_person'] = seatLimited['home'] = true; // in person: always a set number (D-2470)
    }
    autoMeetings = _autoMeetingsStored = j['auto_meetings'] == true;
    final prices = j['mode_prices'];
    for (final k in const ['center', 'home']) {
      modePrices[k] = prices is Map ? PlacePrice.fromJson(prices[k]) : null;
    }
    deliveryLoads++;
  }

  void markSeatsMissing() {
    seatsMissing = true;
    notifyListeners();
  }

  /// A new course starts on the modes of my teacher profile (remote, in person or both). Best effort: no profile,
  /// a failed call or a choice the teacher already made leaves the form as it is.
  Future<void> _defaultModeFromProfile() async {
    if (seatRequestsOff()) return;
    try {
      final r = await _api.get('/api/v1/me/teacher-profile');
      final d = r is Map ? [for (final x in (r['delivery'] as List? ?? const [])) '$x'] : const <String>[];
      final mode = d.contains('offline') ? (d.contains('online') ? 'both' : 'in_person') : null;
      if (mode == null || _setupDirty || _setupCourse != null || deliveryMode != 'online') return;
      deliveryMode = mode;
      notifyListeners();
    } catch (_) {}
  }

  /// An edit of a course that already has students: a change to or from a Quran program is refused.
  bool get programKindLocked => (_setupCourse?.studentsCount ?? 0) > 0;

  int? _keptSubjectId;

  void setProgramKind(String kind) {
    final k = courseProgramKind(kind);
    if (k == programKind) return;
    if (programKindLocked && (k == 'quran' || programKind == 'quran')) return;
    // only a study subject carries a subject: a course drops it, and going back brings it back
    if (k == 'subject') {
      subjectId ??= _keptSubjectId;
    } else if (programKind == 'subject') {
      _keptSubjectId = subjectId;
      subjectId = null;
    }
    programKind = k;
    _setupTouch();
  }

  /// A study subject with no grade chosen: the save was stopped (the targets picker says so, [markAudienceMissing]).
  bool subjectTargetMissing = false;

  /// The subject rule of the audience step: a study subject serves at least one grade.
  bool get subjectTargetsValid => subjectTargetsOk(programKind, targets);

  EduArea? area1, area2;
  String address = '';
  String? countryCode;
  EduCountryCatalog? eduCatalog;

  /// The server refused a save for want of an area (`course_area_required`).
  bool areaMissing = false;

  /// An edit session sends the setup fields only after the course's own detail filled them in, so a list answer that
  /// carries no targets can never wipe the stored ones (the targets list replaces the old one).
  bool _setupReady = true;
  bool _setupDirty = false;
  bool get setupDirty => _setupDirty;

  /// The edit form's detail call failed: the section shows an error line with Retry ([retrySetup]) instead of fields
  /// whose edits would not be sent (D-1315).
  bool setupLoadFailed = false;
  TeacherCourse? _setupCourse;

  void _setupTouch() {
    _setupDirty = true;
    areaMissing = false;
    subjectTargetMissing = false;
    notifyListeners();
  }

  void toggleTarget(CourseTarget t) {
    targets = targets.contains(t) ? ([...targets]..remove(t)) : [...targets, t];
    _setupTouch();
  }

  void setSubject(int? id) {
    subjectId = id;
    _setupTouch();
  }

  void setDeliveryMode(String mode) {
    deliveryMode = mode;
    _setupTouch();
  }

  void setArea(EduArea l1, EduArea? l2) {
    area1 = l1;
    area2 = l2;
    _setupTouch();
  }

  void setAddress(String v) {
    if (v == address) return;
    address = v;
    _setupDirty = true;
  }

  Future<List<EduArea>> loadAreas(int? parentId) => EduCatalog.instance.areas(countryCode ?? AppMarket.country, parentId: parentId);

  /// Marks the save as refused for want of an area (the form shows the bilingual text under the area tile).
  void markAreaMissing() {
    areaMissing = true;
    notifyListeners();
  }

  /// The audience step stopped the save: flags what is missing (the area, a subject's grade); each line shows only
  /// while its own rule fails.
  void markAudienceMissing() {
    areaMissing = true;
    subjectTargetMissing = !subjectTargetsValid;
    notifyListeners();
  }

  @visibleForTesting
  Map<String, dynamic> setupBodyForTest({bool update = false}) => _setupBody(update: update);

  /// The setup fields of a create / update body. An edit session that has not loaded the course's detail yet sends
  /// nothing (see [_setupReady]). An update always sends every field, so a cleared one really clears.
  Map<String, dynamic> _setupBody({required bool update}) {
    if (!_setupReady) return const {};
    final inPerson = deliveryMode != 'online';
    final area = inPerson ? (area2 ?? area1) : null;
    final addr = inPerson && address.trim().isNotEmpty ? address.trim() : null;
    return {
      'country_code': ?countryCode,
      'delivery_mode': deliveryMode,
      'program_kind': programKind,
      if (update || subjectId != null) 'subject_id': subjectId,
      if (update || area != null) 'area_id': area?.id,
      if (update || addr != null) 'address': addr,
      'targets': [for (final t in targets) t.toJson()],
      // where an in-person class happens and each place's own price (null = the base price; the server drops a row)
      if (inPerson && !soldByPackage) ...{
        'in_person_place': inPersonPlace,
        // the available seats of each in-person place, always sent (D-2470; stored with the kill switch off too)
        'capacity_in_person': offersCenter ? capacityInPerson : null,
        'capacity_home': offersHome ? capacityHome : null,
        'mode_prices': {
          for (final k in const ['center', 'home'])
            k: priceRowPlaces.contains(k) ? modePrices[k]?.toJson() : null,
        },
      },
      // the meetings choice is the weekly-times card's: without the card a new course sends off and an edit leaves
      // the stored value alone (D-3100)
      if (keepsSchedule) 'auto_meetings': autoMeetings else if (!update) 'auto_meetings': false,
      // seats by request: a new course sends them when they are on, an edit only when the block was touched
      if (!seatRequestsOff() && (update ? _seatsDirty : seatsOn)) ...{
        'join_by_request': seatsOn,
        'capacity_online': deliveryMode == 'in_person' ? null : capacityOnline,
        if (!inPerson) ...{'capacity_in_person': null, 'capacity_home': null},
        'seat_auto_accept': seatAutoAccept,
      },
    };
  }

  /// The weekly times' recurring meetings follow the switch of an existing course (FB2's `sync-series`: builds the
  /// series of the stored slots when it is turned on, ends them when it is turned off; harmless twice). Best effort.
  /// [force]: slots were added or changed (the series follow them even when the switch itself did not move).
  Future<void> _syncSeries(int courseId, {bool force = false}) async {
    if (!_setupReady || (!force && autoMeetings == _autoMeetingsStored)) return;
    try {
      await _api.post('/api/v1/courses/$courseId/schedules/sync-series');
      _autoMeetingsStored = autoMeetings;
    } catch (_) {}
  }

  /// The platform country: the course's own, else the registration's rule (the first country the server lists, one
  /// cached call), else the market's (AppMarket). Then the catalog.
  Future<void> _loadSetupCatalog(CourseSetup? setup) async {
    var country = setup?.countryCode;
    if (country == null || country.isEmpty) {
      try {
        final picked = pickEduCountry(await EduCountries.load(), null);
        country = picked?.code;
        // a NEW course is priced in its country's currency (SAR in Saudi Arabia), and so are its packages; an edit
        // keeps the course's own, a currency the teacher picked stays
        final code = picked?.currency ?? '';
        if (setup == null && !_currencyChosen && AppCurrency.values.any((c) => c.code == code)) {
          selectedCurrency = AppCurrencyX.fromCode(code);
        }
      } catch (_) {}
    }
    countryCode = (country == null || country.isEmpty) ? AppMarket.country : country;
    eduCatalog = await EduCatalog.instance.load(countryCode!);
    notifyListeners();
  }

  void _applySetup(CourseSetup s) {
    targets = [...s.targets];
    subjectId = s.subject?.id;
    deliveryMode = s.deliveryMode;
    programKind = s.programKind;
    if (!_seatsDirty) {
      joinByRequest = s.joinByRequest;
      capacityOnline = s.capacityOnline;
      capacityInPerson = s.capacityInPerson;
    }
    countryCode = s.countryCode ?? countryCode;
    final a = s.area;
    if (a == null) {
      area1 = area2 = null;
    } else {
      final p = a.parent;
      EduArea mk(CourseNamed n, int level) =>
          EduArea(id: n.id, key: '', nameAr: n.nameAr, nameEn: n.nameEn, level: level, hasChildren: false);
      area1 = mk(p ?? a, 1);
      area2 = p == null ? null : mk(a, 2);
    }
    address = s.address ?? '';
  }

  /// The edit form's own detail call fills the setup (the list answer may not carry targets). Edits made while it
  /// loads win over it; a failed call leaves [setupLoadFailed] set, so the form offers Retry instead of fields whose
  /// edits would not be sent.
  Future<void> _loadSetupFor(TeacherCourse course) async {
    _setupCourse = course;
    _setupReady = false;
    setupLoadFailed = false;
    if (!_setupDirty) _applySetup(course.setup);
    await _loadSetupCatalog(course.setup);
    try {
      final r = await _api.get('/api/v1/courses/${course.id}');
      if (r is! Map<String, dynamic>) throw const FormatException('course detail');
      if (!_setupDirty) {
        _applySetup(CourseSetup.fromJson(r));
        _applyDelivery(r);
      }
      _setupReady = true;
    } catch (_) {
      setupLoadFailed = true;
    }
    notifyListeners();
  }

  /// Retry after [setupLoadFailed].
  Future<void> retrySetup() async {
    final c = _setupCourse;
    if (c == null) return;
    setupLoadFailed = false;
    notifyListeners();
    await _loadSetupFor(c);
  }

  /// Options not already chosen as a next-course step (so the picker
  /// doesn't offer the same course twice).
  List<Map<String, dynamic>> get availableNextCourseOptions {
    final chosen = selectedNextCourses.map((c) => c['id']).toSet();
    return otherCourses.where((c) => !chosen.contains(c['id'])).toList();
  }

  void addNextCourse(Map<String, dynamic> course) {
    selectedNextCourses = [...selectedNextCourses, course];
    _listsChanged = true;
    notifyListeners();
  }

  void removeNextCourseAt(int index) {
    selectedNextCourses = [...selectedNextCourses]..removeAt(index);
    _listsChanged = true;
    notifyListeners();
  }

  void moveNextCourse(int from, int to) {
    if (to < 0 || to >= selectedNextCourses.length) return;
    final updated = [...selectedNextCourses];
    final item = updated.removeAt(from);
    updated.insert(to, item);
    selectedNextCourses = updated;
    _listsChanged = true;
    notifyListeners();
  }

  void toggleRecommendedCourse(int courseId) {
    if (!selectedRecommendedCourseIds.remove(courseId)) {
      selectedRecommendedCourseIds.add(courseId);
    }
    _listsChanged = true;
    notifyListeners();
  }

  Future<void> _loadOtherCourses({int? excludeCourseId}) async {
    // the mode's side only (an organization's course links to its own courses), every course (not the first 20)
    final result = await run(() => _api.get('/api/v1/my-courses', queryParams: {'limit': 100, ...modeCourseScopeQuery()}));
    if (result['items'] is List) {
      otherCourses = (result['items'] as List<dynamic>)
          .whereType<dynamic>()
          .where((c) => c['id'] != excludeCourseId)
          .map(
            (c) => {
          'id': c['id'],
          'text': (c['name'] ?? c['title'] ?? '').toString(),
        },
      )
          .toList();
    } else {
      otherCourses = [];
    }
    notifyListeners();
  }

  void _restoreNextCourses(TeacherCourse course) {
    final byId = {for (final c in otherCourses) c['id']: c};
    selectedNextCourses = course.nextCourseIds
        .where(byId.containsKey)
        .map((id) => byId[id]!)
        .toList();
  }

  // ── Form list state ──────────────────────────────────────────────────────

  CourseFormState _form = const CourseFormState();

  CourseFormState get form => _form;

  /// True when any list (certificates / tools / prerequisites) changed vs
  /// the original course — used to enable the save button independently of
  /// the text fields.
  bool _listsChanged = false;

  bool get listsChanged => _listsChanged;

  /// Weekly appointments added locally while creating a new course (the
  /// course has no id yet, so these can't be POSTed until after creation).
  List<PendingSchedule> _pendingSchedules = [];

  List<PendingSchedule> get pendingSchedules =>
      List.unmodifiable(_pendingSchedules);

  // ─────────────────────────────────────────────────────────────────────────
  // Initialise
  // ─────────────────────────────────────────────────────────────────────────

  /// Call once from initState when opening in CREATE mode.
  /// [programKind] presets the program type (the Quran teacher hub opens the form with `'quran'`).
  /// [classicFlow]: the packages flow is not available for this course at all (packages off, an organization), so the
  /// weekly-times card stays ([keepsSchedule]).
  Future<void> initCreate(BuildContext context, {String programKind = 'course', bool classicFlow = false}) async {
    _form = const CourseFormState();
    keepsSchedule = classicFlow;
    selectedSpecialization = null;
    // the wizard no longer asks "live / recorded / both" (D-2470): it gated nothing, so a new course is `both` and the
    // teacher holds live classes and adds recordings as they please; an edit keeps the stored value
    selectedTeachingType = teachingTypes[2]; // both
    selectedCurrency = AppCurrencyX.market;
    _currencyChosen = false;
    defaultPlanIndex = 0;
    selectedNextCourses = [];
    selectedRecommendedCourseIds = {};
    level = null;
    tags = [];
    nextCoursesInPath = false;
    _listsChanged = false;
    _pendingSchedules = [];
    targets = [];
    subjectId = null;
    deliveryMode = 'online';
    this.programKind = courseProgramKind(programKind);
    subjectTargetMissing = false;
    area1 = area2 = null;
    address = '';
    _setupReady = true;
    _setupDirty = false;
    setupLoadFailed = false;
    _setupCourse = null;
    joinByRequest = false;
    capacityOnline = capacityInPerson = capacityHome = null;
    _seatsDirty = seatsMissing = false;
    inPersonPlace = 'center';
    seatAutoAccept = false;
    // the recommended choice where the card is shown; off where it is not (D-3100)
    autoMeetings = keepsSchedule;
    _autoMeetingsStored = false;
    seatLimited
      ..['online'] = false
      ..['in_person'] = true
      ..['home'] = true;
    modePrices
      ..['center'] = null
      ..['home'] = null;
    notifyListeners();
    await Future.wait([_loadCategories(context), _loadOtherCourses(), _loadSetupCatalog(null), _defaultModeFromProfile()]);
  }

  /// Call once from initState when opening in UPDATE mode.
  /// [classicFlow]: as for [initCreate]. A legacy course (not sold by package) with saved times keeps its card too.
  Future<void> initUpdate(BuildContext context, TeacherCourse course, {bool classicFlow = false}) async {
    keepsSchedule = classicFlow || (!course.sellsByPackage && course.schedules.isNotEmpty);
    _form = CourseFormState(
      schedules: List.of(course.schedules),
      certificates: course.certificates.map((e) => e.title).toList(),
      tools: course.tools.map((e) => e.name).toList(),
      prerequisites: course.prerequisites.map((e) => e.title).toList(),
    );
    selectedSpecialization = null;
    selectedTeachingType = teachingTypes.firstWhere(
          (t) => t['text'] == course.type.toString().split('.').last.toLowerCase(),
      orElse: () => teachingTypes[1],
    );
    selectedCurrency = course.currency;
    defaultPlanIndex = course.defaultPricePlanIndex;
    selectedRecommendedCourseIds = course.recommendedCourseIds.toSet();
    level = course.level;
    tags = [...course.tags];
    _listsChanged = false;
    _setupDirty = false;
    _seatsDirty = seatsMissing = false;
    // an edit starts on the stored meetings choice (off until the course's detail says otherwise)
    autoMeetings = _autoMeetingsStored = false;
    _pendingSchedules = [];
    _editedSchedules.clear();
    notifyListeners();

    await Future.wait([
      _loadCategories(context),
      _loadOtherCourses(excludeCourseId: course.id),
      _loadSetupFor(course),
    ]);
    _restoreSpecialization(course);
    _restoreNextCourses(course);
    notifyListeners();
  }

  Future<void> _loadCategories(BuildContext context) async {
    specializations = await context
        .read<CategoriesProvider>()
        .getSpecialization();
    notifyListeners();
  }

  void _restoreSpecialization(TeacherCourse course) {
    try {
      selectedSpecialization = specializations.firstWhere(
            (s) =>
        s['text'] ==
            (
            AppConfig.lang == 'ar'
                ? course.category!.nameAr
                : course.category!.nameEn,
            ),
      );
    } catch (_) {
      selectedSpecialization = null;
    }
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Dropdown helpers
  // ─────────────────────────────────────────────────────────────────────────

  void onChangeSpecialization(int i, ExpansibleController ctrl) {
    ctrl.collapse();
    selectedSpecialization = specializations[i];
    _listsChanged = true;
    notifyListeners();
  }

  void onChangeTeachingType(String type, ExpansibleController ctrl) {
    ctrl.collapse();
    selectedTeachingType = teachingTypes.firstWhere(
          (item) => item['text'] == type,
    );
    _listsChanged = true;
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // List mutation helpers (certificates / tools / prerequisites)
  // ─────────────────────────────────────────────────────────────────────────

  void addFormCertificate(String title) {
    _form = _form.copyWith(certificates: [..._form.certificates, title]);
    _listsChanged = true;
    notifyListeners();
  }

  void removeFormCertificate(int index) {
    _form = _form.copyWith(
      certificates: List.of(_form.certificates)..removeAt(index),
    );
    _listsChanged = true;
    notifyListeners();
  }

  void addFormTool(String name) {
    _form = _form.copyWith(tools: [..._form.tools, name]);
    _listsChanged = true;
    notifyListeners();
  }

  void removeFormTool(int index) {
    _form = _form.copyWith(tools: List.of(_form.tools)..removeAt(index));
    _listsChanged = true;
    notifyListeners();
  }

  /// Saved slots changed in place on this visit (id → the new values): an update sends `PUT /schedules/{id}`, which
  /// moves the slot's recurring meeting from today on (FB2).
  final Map<int, PendingSchedule> _editedSchedules = {};

  /// Changes the saved slot at [index] in place (its id is kept, so its meeting series is split, not lost).
  void editFormSchedule(int index, PendingSchedule v) {
    final old = _form.schedules[index];
    _editedSchedules[old.id] = v;
    _form = _form.copyWith(
      schedules: List.of(_form.schedules)
        ..[index] = CourseSchedule(id: old.id, courseId: old.courseId, day: v.day, startTime: v.startTime, endTime: v.endTime),
    );
    _listsChanged = true;
    notifyListeners();
  }

  void removeFormSchedule(int index) {
    _form = _form.copyWith(
      schedules: List.of(_form.schedules)..removeAt(index),
    );
    _listsChanged = true;
    notifyListeners();
  }

  void addPendingSchedule(PendingSchedule schedule) {
    _pendingSchedules = [..._pendingSchedules, schedule];
    _listsChanged = true;
    notifyListeners();
  }

  void removePendingSchedule(int index) {
    _pendingSchedules = List.of(_pendingSchedules)..removeAt(index);
    _listsChanged = true;
    notifyListeners();
  }

  void addFormPrerequisite(String title) {
    _form = _form.copyWith(prerequisites: [..._form.prerequisites, title]);
    _listsChanged = true;
    notifyListeners();
  }

  void removeFormPrerequisite(int index) {
    _form = _form.copyWith(
      prerequisites: List.of(_form.prerequisites)..removeAt(index),
    );
    _listsChanged = true;
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CREATE
  // ─────────────────────────────────────────────────────────────────────────

  Future<TeacherCourse?> submitCreate({
    required String titleAr,
    required String titleEn,
    required String descriptionAr,
    required String descriptionEn,
    required String type, // live | recorded | both
    double fees = 0, // YEARLY price
    double? priceMonthly, // optional plans (null = not offered)
    double? priceSixMonths,
    double? totalHours,
    XFile? logoFile,
    double? discountPercentage,
    bool isPrivate = false,
    String? accessCode,
    int? discountDays,
    String? certificateTemplateTitle,
    XFile? certificateTemplateFile,
    bool publish = false,
    bool? showPriceHome, // `show_price_home` (server 0229): the price on the student home's card
    bool sellsByPackage = false, // courses -> packages: a course sold only through its packages (set at creation)
  }) async {
    final result = await run(
          () => _api.post(
        '/api/v1/courses',
        body: {
      if (titleAr.trim().isNotEmpty) 'name_ar': titleAr.trim(),
      if (titleEn.trim().isNotEmpty) 'name_en': titleEn.trim(),
      if (descriptionAr.trim().isNotEmpty)
      'description_ar': descriptionAr.trim(),
      if (descriptionEn.trim().isNotEmpty)
      'description_en': descriptionEn.trim(),
      'type': type,
      'is_private': isPrivate,
      if (isPrivate && (accessCode ?? '').trim().isNotEmpty)
      'access_code': accessCode!.trim(),
      'show_price_home': ?showPriceHome,
      if (sellsByPackage) 'sells_by_package': true,
      'fees': fees,
      'price_monthly': ?priceMonthly,
      'price_six_months': ?priceSixMonths,
      'default_price_plan_index': defaultPlanIndex,
      'currency': selectedCurrency.code,
      if (selectedSpecialization?['id'] != null)
      'category_id': selectedSpecialization!['id'],
      'hours': ?totalHours,
      'next_course_ids': selectedNextCourses.map((c) => c['id']).toList(),
      'level': ?level,
      if (tags.isNotEmpty) 'tags': tags,
      'recommended_course_ids': selectedRecommendedCourseIds.toList(),
      'discount_percentage': ?discountPercentage,
      'discount_days': ?discountDays,
      ..._setupBody(update: false),
      },
      ),
    );

    if (result is! Map<String, dynamic>) return null;
    TeacherCourse created = TeacherCourse.fromJson(result);

    // Step 2: upload image if provided
    if (logoFile != null) {
      final withImage = await _uploadImage(logoFile, courseId: created.id);
      if (withImage != null) created = withImage;
    }

    // Step 3: publish immediately if requested (otherwise stays a draft)
    if (publish) {
      final pubResult = await run(
            () => _api.post('/api/v1/courses/${created.id}/publish'),
      );
      if (pubResult != null) created = created.copyWith(isPublished: true);
    }

    // Step 4: persist extras in parallel
    await Future.wait([
      for (final s in _pendingSchedules)
        _addSchedule(
          created.id,
          day: s.day,
          startTime: s.startTime,
          endTime: s.endTime,
        ),
      for (final t in _form.certificates) _addCertificate(created.id, title: t),
      for (final t in _form.tools) _addTool(created.id, name: t),
      for (final pr in _form.prerequisites)
        _addPrerequisite(created.id, title: pr),
    ]);

    // Step 4.5: optional certificate template set up during creation
    if (certificateTemplateFile != null &&
        (certificateTemplateTitle?.trim().isNotEmpty ?? false)) {
      await _createCertificateWithTemplate(
        created.id,
        certificateTemplateTitle!.trim(),
        certificateTemplateFile,
      );
    }

    if (autoMeetings && _pendingSchedules.isNotEmpty) await _syncSeries(created.id, force: true);

    // Step 5: re-fetch to get full populated course
    final refreshed = await _fetchCourseDetail(created.id) ?? created;
    _pendingSchedules = [];
    return refreshed;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // UPDATE
  // ─────────────────────────────────────────────────────────────────────────

  Future<TeacherCourse?> submitUpdate(
      TeacherCourse original, {
        required String titleAr,
        required String titleEn,
        required String descriptionAr,
        required String descriptionEn,
        required String type,
        bool isPrivate = false,
        String? accessCode,
        double? fees, // YEARLY price
        double? priceMonthly, // always sent: null = stop offering the plan
        double? priceSixMonths,
        double? totalHours,
        XFile? logoFile,
        double? discountPercentage,
        bool clearDiscount = false,
        int? discountDays,
        bool? showPriceHome,
        bool closePackages = false, // after a 409 `modes_in_use`: save and pause the packages that use a removed mode
      }) async {
    final patchResult = await run(
          () => _api.put(
        '/api/v1/courses/${original.id}',
        body: {
      // always sent, so emptying one language really clears it
      'name_ar': titleAr.trim(),
      'name_en': titleEn.trim(),
      'description_ar': descriptionAr.trim(),
      'description_en': descriptionEn.trim(),
      'type': type,
      'is_private': isPrivate,
      if (isPrivate && (accessCode ?? '').trim().isNotEmpty)
      'access_code': accessCode!.trim(),
      'show_price_home': ?showPriceHome,
      if (closePackages) 'close_packages': true,
      'fees': ?fees,
      'price_monthly': priceMonthly,
      'price_six_months': priceSixMonths,
      'default_price_plan_index': defaultPlanIndex,
      'currency': selectedCurrency.code,
      if (selectedSpecialization?['id'] != null)
      'category_id': selectedSpecialization!['id'],
      'total_hours': ?totalHours,
      if (!nextCoursesInPath) 'next_course_ids': selectedNextCourses.map((c) => c['id']).toList(),
      'level': level,
      'tags': tags,
      'recommended_course_ids': selectedRecommendedCourseIds.toList(),
      if (clearDiscount)
      'discount_percentage': null
      else 'discount_percentage': ?discountPercentage,
      'discount_days': ?discountDays,
      ..._setupBody(update: true),
      },
      ),
    );

    if (patchResult is! Map<String, dynamic>) return null;

    // Step 2: diff lists
    final removedScheduleIds = original.schedules
        .where((o) => !_form.schedules.any((f) => f.id == o.id))
        .map((s) => s.id)
        .toList();

    final removedCertIds = original.certificates
        .where((o) => !_form.certificates.contains(o.title))
        .map((c) => c.id)
        .toList();
    final newCerts = _form.certificates
        .where((t) => !original.certificates.any((o) => o.title == t))
        .toList();

    final removedToolIds = original.tools
        .where((o) => !_form.tools.contains(o.name))
        .map((t) => t.id)
        .toList();
    final newTools = _form.tools
        .where((n) => !original.tools.any((o) => o.name == n))
        .toList();

    final removedPrereqIds = original.prerequisites
        .where((o) => !_form.prerequisites.contains(o.title))
        .map((pr) => pr.id)
        .toList();
    final newPrereqs = _form.prerequisites
        .where((t) => !original.prerequisites.any((o) => o.title == t))
        .toList();

    // Step 3: apply all changes in parallel
    await Future.wait([
      if (logoFile != null) _uploadImage(logoFile, courseId: original.id),
      for (final id in removedScheduleIds) _removeSchedule(id),
      for (final e in _editedSchedules.entries)
        if (!removedScheduleIds.contains(e.key)) _editSchedule(e.key, e.value),
      for (final id in removedCertIds) _removeCertificate(id),
      for (final id in removedToolIds) _removeTool(id),
      for (final id in removedPrereqIds) _removePrerequisite(id),
      for (final s in _pendingSchedules)
        _addSchedule(
          original.id,
          day: s.day,
          startTime: s.startTime,
          endTime: s.endTime,
        ),
      for (final t in newCerts) _addCertificate(original.id, title: t),
      for (final t in newTools) _addTool(original.id, name: t),
      for (final pr in newPrereqs) _addPrerequisite(original.id, title: pr),
    ]);

    await _syncSeries(original.id, force: _pendingSchedules.isNotEmpty || _editedSchedules.isNotEmpty);
    _editedSchedules.clear();

    final refreshed =
        await _fetchCourseDetail(original.id) ??
            TeacherCourse.fromJson(patchResult);
    _pendingSchedules = [];
    return refreshed;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Course progress status (in_progress / completed) — separate from
  // publish/draft, which TeacherProvider already handles.
  // ─────────────────────────────────────────────────────────────────────────

  Future<TeacherCourse?> updateStatus(int courseId, CourseStatus status) async {
    final result = await run(
          () => _api.put(
        '/api/v1/courses/$courseId/status',
        body: {'status': status.apiValue},
      ),
    );
    if (result is Map<String, dynamic>) return TeacherCourse.fromJson(result);
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Private API helpers
  // ─────────────────────────────────────────────────────────────────────────

  Future<TeacherCourse?> _fetchCourseDetail(int courseId) async {
    final result = await run(() => _api.get('/api/v1/courses/$courseId'));
    if (result is Map<String, dynamic>) return TeacherCourse.fromJson(result);
    return null;
  }

  /// Removes the course cover at once (D-880, `DELETE /courses/{id}/image`, harmless twice): the answer is the
  /// course with no `image_url`, for the list and the page to show the default cover. Throws [ApiException].
  Future<TeacherCourse> removeImage(int courseId) async {
    final r = await _api.delete('/api/v1/courses/$courseId/image');
    return TeacherCourse.fromJson(r as Map<String, dynamic>);
  }

  Future<TeacherCourse?> _uploadImage(
      XFile logoFile, {
        required int courseId,
      }) async {
    try {
      final ext = p
          .extension(logoFile.path)
          .replaceFirst('.', '')
          .toLowerCase();
      final mimeType = switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      final bytes = await logoFile.readAsBytes();
      final filename = p.basename(logoFile.path).isNotEmpty
          ? p.basename(logoFile.path)
          : 'image.${ext.isEmpty ? 'jpg' : ext}';

      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      });
      final response = await _api.dio.post(
        '/api/v1/courses/$courseId/image',
        data: formData,
      );
      if (response.statusCode != 200) return null;
      return TeacherCourse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      log('uploadImage ❌ ${e.response?.statusCode}: ${e.response?.data}');
      return null;
    } catch (e) {
      log('uploadImage ❌ unexpected: $e');
      return null;
    }
  }

  /// Creates a certificate on the freshly-created course and immediately
  /// uploads its template image — used for the optional "certificate
  /// template" widget in the course-creation form. Failures are logged but
  /// never block course creation from succeeding (the teacher can always
  /// add/fix the certificate afterward from the certificate manager).
  Future<void> _createCertificateWithTemplate(
      int courseId,
      String title,
      XFile file,
      ) async {
    final certResult = await run(
          () => _api.post(
        '/api/v1/courses/$courseId/certificates',
        body: {'title': title},
      ),
    );
    if (certResult is! Map<String, dynamic>) return;
    final certId = certResult['id'] as int?;
    if (certId == null) return;
    await _uploadCertificateTemplateBytes(certId, file);
  }

  /// Used by the EDIT-mode certificate template card. If the course
  /// already has a certificate ([existingCertificateId] non-null), the
  /// template is uploaded straight to it; otherwise a certificate is
  /// created first (using [title]) and the template attached to that.
  /// Returns the new template URL on success, or null on failure.
  Future<String?> updateCertificateTemplate({
    required int courseId,
    int? existingCertificateId,
    required String title,
    required XFile file,
  }) async {
    int? certId = existingCertificateId;
    if (certId == null) {
      final certResult = await run(
            () => _api.post(
          '/api/v1/courses/$courseId/certificates',
          body: {'title': title},
        ),
      );
      if (certResult is! Map<String, dynamic>) return null;
      certId = certResult['id'] as int?;
      if (certId == null) return null;
    }
    return _uploadCertificateTemplateBytes(certId, file);
  }

  Future<String?> _uploadCertificateTemplateBytes(
      int certId,
      XFile file,
      ) async {
    try {
      final ext = p.extension(file.path).replaceFirst('.', '').toLowerCase();
      final mimeType = switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      final bytes = await file.readAsBytes();
      final filename = p.basename(file.path).isNotEmpty
          ? p.basename(file.path)
          : 'template.${ext.isEmpty ? 'jpg' : ext}';

      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      });
      final response = await _api.dio.post(
        '/api/v1/certificates/$certId/template',
        data: formData,
      );
      if (response.statusCode != 200) return null;
      final data = response.data as Map<String, dynamic>;
      return data['template_url'] as String?;
    } on DioException catch (e) {
      log(
        'uploadCertificateTemplate ❌ ${e.response?.statusCode}: ${e.response?.data}',
      );
      return null;
    } catch (e) {
      log('uploadCertificateTemplate ❌ unexpected: $e');
      return null;
    }
  }

  Future<void> _addSchedule(
      int courseId, {
        required String day,
        required String startTime,
        required String endTime,
      }) => run(
        () => _api.post(
      '/api/v1/courses/$courseId/schedules',
      body: {'day': day, 'start_time': startTime, 'end_time': endTime},
    ),
  );

  Future<void> _editSchedule(int scheduleId, PendingSchedule s) => run(
        () => _api.put(
          '/api/v1/schedules/$scheduleId',
          body: {'day': s.day, 'start_time': s.startTime, 'end_time': s.endTime},
        ),
      );

  Future<void> _removeSchedule(int scheduleId) =>
      run(() => _api.delete('/api/v1/schedules/$scheduleId'));

  Future<void> _addCertificate(int courseId, {required String title}) => run(
        () => _api.post(
      '/api/v1/courses/$courseId/certificates',
      body: {'title': title},
    ),
  );

  Future<void> _removeCertificate(int certId) =>
      run(() => _api.delete('/api/v1/certificates/$certId'));

  Future<void> _addTool(int courseId, {required String name}) => run(
        () => _api.post('/api/v1/courses/$courseId/tools', body: {'title': name}),
  );

  Future<void> _removeTool(int toolId) =>
      run(() => _api.delete('/api/v1/tools/$toolId'));

  Future<void> _addPrerequisite(int courseId, {required String title}) => run(
        () => _api.post(
      '/api/v1/courses/$courseId/prerequisites',
      body: {'title': title},
    ),
  );

  Future<void> _removePrerequisite(int prereqId) =>
      run(() => _api.delete('/api/v1/prerequisites/$prereqId'));
}