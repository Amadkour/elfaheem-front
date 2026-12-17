// lib/features/org/govorg/go_space_models.dart — the gov-org Phase 6 payloads (B8: spaces, bookings, fault
// tickets, the timetable builder, teaching loads, plans; D-2590 – D-2599). Shapes: back
// `features/org/govorg/api/govorg_spaces_router.py` and FLUTTER_API_CHANGES.md (Phase 6).
// Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart' show GovChipCategory;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
List<int> _ints(Object? v) => [for (final x in (v is List ? v : const [])) ?_intOrNull(x)];
List<String> _strs(Object? v) => [for (final x in (v is List ? v : const [])) '$x'];

/// The chip category of a Space, booking, ticket, version or plan status.
GovChipCategory goSpaceChip(String s) => switch (s) {
      'active' || 'approved' || 'published' || 'closed' || 'completed' || 'fixed' || 'done' || 'signed' || 'free' => GovChipCategory.positive,
      'out_of_service' || 'rejected' || 'cancelled' || 'no_show' || 'cannot_repair' || 'late' || 'out' || 'duplicate' => GovChipCategory.negative,
      'pending' || 'new' || 'assigned' || 'in_progress' || 'department_review' || 'committee_review' || 'under_review' || 'on_track' || 'busy' || 'in_use' =>
        GovChipCategory.withUnit,
      'waiting' || 'reopened' || 'at_risk' || 'due' => GovChipCategory.withOther,
      'draft' || 'not_started' => GovChipCategory.waitingApplicant,
      _ => GovChipCategory.inactive,
    };

/// The fit dot: ok / amber / hard (FAC-R12).
enum GoFit { ok, amber, hard }

GoFit goFit(String s) => switch (s) {
      'hard' => GoFit.hard,
      'amber' => GoFit.amber,
      _ => GoFit.ok,
    };

// ═════ spaces ═════

class GoSpace {
  const GoSpace({
    required this.id,
    this.roomId = 0,
    this.code,
    this.name = '',
    this.type = 'classroom',
    this.status = 'draft',
    this.band = 'out',
    this.capacity = 0,
    this.capacityExam,
    this.stations,
    this.workingStations,
    this.building,
    this.floor,
    this.owningUnit,
    this.keeper,
    this.keeperLabel = '',
    this.bookingPolicy = 'approval',
    this.features = const [],
    this.openTickets = 0,
    this.done = 0,
    this.of = 0,
    this.missing = const [],
    this.today = const [],
    this.qrLink,
    this.normWarning,
    this.items = const [],
    this.tickets = const [],
    this.readiness = const [],
    this.canEdit = false,
    this.canManage = false,
  });

  factory GoSpace.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['completeness']);
    return GoSpace(
      id: asInt(j['id']),
      roomId: asInt(j['room_id']),
      code: asStrOrNull(j['code']),
      name: asStr(j['name']),
      type: asStr(j['type'], 'classroom'),
      status: asStr(j['status'], 'draft'),
      band: asStr(j['band'], 'out'),
      capacity: asInt(j['capacity_teaching']),
      capacityExam: _intOrNull(j['capacity_exam']),
      stations: _intOrNull(j['stations']),
      workingStations: _intOrNull(j['working_stations']),
      building: asStrOrNull(asMap(j['building'])['name']),
      floor: asStrOrNull(j['floor']),
      owningUnit: asStrOrNull(asMap(j['owning_unit'])['name']),
      keeper: asStrOrNull(asMap(j['keeper'])['name']),
      keeperLabel: asStr(j['keeper_label']),
      bookingPolicy: asStr(j['booking_policy'], 'approval'),
      features: _strs(j['features']),
      openTickets: asInt(j['open_tickets']),
      done: asInt(c['done']),
      of: asInt(c['of']),
      missing: _strs(c['missing']),
      today: [for (final t in asMapList(j['today'])) (course: asStr(t['course']), period: asStr(t['period']))],
      qrLink: asStrOrNull(j['qr_link']),
      normWarning: asStrOrNull(j['norm_warning']),
      items: [for (final i in asMapList(j['items'])) GoSpaceItem.fromJson(i)],
      tickets: [for (final t in asMapList(j['tickets'])) GoTicket.fromJson(t)],
      readiness: [for (final r in asMapList(j['readiness'])) GoReadiness.fromJson(r)],
      canEdit: asBool(j['can_edit']),
      canManage: asBool(j['can_manage']),
    );
  }

  final int id;
  final int roomId;
  final String? code;
  final String name;
  final String type;
  final String status;
  final String band;
  final int capacity;
  final int? capacityExam;
  final int? stations;
  final int? workingStations;
  final String? building;
  final String? floor;
  final String? owningUnit;
  final String? keeper;
  final String keeperLabel;
  final String bookingPolicy;
  final List<String> features;
  final int openTickets;
  final int done;
  final int of;
  final List<String> missing;
  final List<({String course, String period})> today;
  final String? qrLink;
  final String? normWarning;
  final List<GoSpaceItem> items;
  final List<GoTicket> tickets;
  final List<GoReadiness> readiness;
  final bool canEdit;
  final bool canManage;

  double get completeness => of == 0 ? 1 : done / of;
}

class GoSpaceItem {
  const GoSpaceItem({required this.id, this.tag = '', this.name = '', this.serial, this.custodian, this.condition = 'working', this.position, this.flag});

  factory GoSpaceItem.fromJson(Map<String, dynamic> j) => GoSpaceItem(
        id: asInt(j['id']),
        tag: asStr(j['tag']),
        name: asStr(j['name']),
        serial: asStrOrNull(j['serial']),
        custodian: asStrOrNull(j['custodian']),
        condition: asStr(j['condition'], 'working'),
        position: asStrOrNull(j['position']),
        flag: asStrOrNull(j['flag']),
      );

  final int id;
  final String tag;
  final String name;
  final String? serial;
  final String? custodian;
  final String condition;
  final String? position;
  final String? flag;
}

class GoReadiness {
  const GoReadiness({required this.id, this.status = 'due', this.kind = 'term', this.lines = const [], this.dueOn, this.signers = const []});

  factory GoReadiness.fromJson(Map<String, dynamic> j) => GoReadiness(
        id: asInt(j['id']),
        status: asStr(j['status'], 'due'),
        kind: asStr(j['kind'], 'term'),
        lines: [for (final l in asMapList(j['lines'])) (key: asStr(l['key']), label: asStr(l['label_ar']), state: asStrOrNull(l['state']))],
        dueOn: asStrOrNull(j['due_on']),
        signers: [for (final s in asMapList(j['signers'])) asStr(s['name'])],
      );

  final int id;
  final String status;
  final String kind;
  final List<({String key, String label, String? state})> lines;
  final String? dueOn;
  final List<String> signers;
}

// ═════ bookings ═════

class GoBooking {
  const GoBooking({required this.id, this.space = '', this.purpose = '', this.slots = const [], this.attendees = 0, this.status = 'pending', this.requester = '', this.reason, this.number});

  factory GoBooking.fromJson(Map<String, dynamic> j) => GoBooking(
        id: asInt(j['id']),
        space: asStr(j['space']),
        purpose: asStr(j['purpose']),
        slots: [for (final s in asMapList(j['slots'])) (date: asStr(s['date']), from: asStr(s['from']), to: asStr(s['to']))],
        attendees: asInt(j['attendees']),
        status: asStr(j['status'], 'pending'),
        requester: asStr(asMap(j['requester'])['name']),
        reason: asStrOrNull(j['reason']),
        number: asStrOrNull(j['request_number']),
      );

  final int id;
  final String space;
  final String purpose;
  final List<({String date, String from, String to})> slots;
  final int attendees;
  final String status;
  final String requester;
  final String? reason;
  final String? number;
}

class GoRoomOption {
  const GoRoomOption({required this.spaceId, this.name = '', this.capacity = 0, this.fit = GoFit.ok, this.fitLabel = ''});

  factory GoRoomOption.fromJson(Map<String, dynamic> j) => GoRoomOption(
        spaceId: asInt(j['space_id']),
        name: asStr(j['name']),
        capacity: asInt(j['capacity']),
        fit: goFit(asStr(j['fit'])),
        fitLabel: asStr(j['fit_label']),
      );

  final int spaceId;
  final String name;
  final int capacity;
  final GoFit fit;
  final String fitLabel;
}

// ═════ tickets ═════

class GoTicket {
  const GoTicket({
    required this.id,
    this.space,
    this.sector = '',
    this.description,
    this.status = 'new',
    this.priority = 'normal',
    this.blocksUse = false,
    this.blockConfirmed = false,
    this.assignee,
    this.metoo = 0,
    this.respondBy,
    this.waitReason,
    this.number,
    this.actions = const [],
    this.workLog = const [],
    this.downtimeHours = 0,
    this.reporter,
  });

  factory GoTicket.fromJson(Map<String, dynamic> j) => GoTicket(
        id: asInt(j['id']),
        space: asStrOrNull(j['space']),
        sector: asStr(j['sector']),
        description: asStrOrNull(j['description']),
        status: asStr(j['status'], 'new'),
        priority: asStr(j['priority'], 'normal'),
        blocksUse: asBool(j['blocks_use']),
        blockConfirmed: asBool(j['block_confirmed']),
        assignee: asStrOrNull(asMap(j['assignee'])['name']),
        metoo: asInt(j['metoo']),
        respondBy: asStrOrNull(j['respond_by']),
        waitReason: asStrOrNull(j['wait_reason']),
        number: asStrOrNull(j['request_number']),
        actions: _strs(j['actions']),
        workLog: [for (final l in asMapList(j['work_log'])) asStr(l['text'])],
        downtimeHours: asDouble(j['downtime_hours']),
        reporter: asStrOrNull(j['reporter']),
      );

  final int id;
  final String? space;
  final String sector;
  final String? description;
  final String status;
  final String priority;
  final bool blocksUse;
  final bool blockConfirmed;
  final String? assignee;
  final int metoo;
  final String? respondBy;
  final String? waitReason;
  final String? number;
  final List<String> actions;
  final List<String> workLog;
  final double downtimeHours;
  final String? reporter;
}

class GoBoard {
  const GoBoard({this.columns = const {}, this.technicians = const [], this.canAssign = false});

  factory GoBoard.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['columns']);
    return GoBoard(
      columns: {for (final k in boardColumns) k: [for (final t in asMapList(c[k])) GoTicket.fromJson(t)]},
      technicians: [for (final t in asMapList(j['technicians'])) (id: asInt(t['user_id']), name: asStr(t['name']))],
      canAssign: asBool(j['can_assign']),
    );
  }

  static const boardColumns = ['new', 'assigned', 'in_progress', 'waiting', 'fixed'];

  final Map<String, List<GoTicket>> columns;
  final List<({int id, String name})> technicians;
  final bool canAssign;

  bool get isEmpty => columns.values.every((l) => l.isEmpty);
}

/// The public room card of a door QR.
class GoQrCard {
  const GoQrCard({this.orgName = '', this.name = '', this.status = 'active', this.sectors = const [], this.open = const [], this.items = const []});

  factory GoQrCard.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['space']);
    return GoQrCard(
      orgName: asStr(asMap(j['org'])['name_ar']),
      name: asStr(s['name']),
      status: asStr(s['status'], 'active'),
      sectors: _strs(j['sectors']),
      open: [for (final t in asMapList(j['open_tickets'])) (id: asInt(t['id']), sector: asStr(t['sector']), metoo: asInt(t['metoo']), itemId: _intOrNull(t['space_item_id']))],
      items: [for (final i in asMapList(j['items'])) (id: asInt(i['id']), name: asStr(i['name']))],
    );
  }

  final String orgName;
  final String name;
  final String status;
  final List<String> sectors;
  final List<({int id, String sector, int metoo, int? itemId})> open;
  final List<({int id, String name})> items;
}

// ═════ timetable ═════

class GoTtVersion {
  const GoTtVersion({required this.id, this.number = 1, this.revision = 0, this.status = 'draft', this.name = '', this.councilRef, this.canUndo = false, this.signoffs = const {}, this.myTurn = false});

  factory GoTtVersion.fromJson(Map<String, dynamic> j) => GoTtVersion(
        id: asInt(j['id']),
        number: asInt(j['number'], 1),
        revision: asInt(j['revision']),
        status: asStr(j['status'], 'draft'),
        name: asStr(j['name']),
        councilRef: asStrOrNull(j['council_ref']),
        canUndo: asBool(j['can_undo']),
        signoffs: {for (final e in asMap(j['signoffs']).entries) int.tryParse(e.key) ?? 0: asStr(asMap(e.value)['ref'])},
        myTurn: asBool(j['my_turn']),
      );

  final int id;
  final int number;
  final int revision;
  final String status;
  final String name;
  final String? councilRef;
  final bool canUndo;
  final Map<int, String> signoffs;

  /// The review waits on the caller now (a department head's sign-off, the planner, the leadership): T11.
  final bool myTurn;
}

class GoPlacement {
  const GoPlacement({required this.slotId, this.activityId = 0, this.title = '', this.day = '', this.periodId = 0, this.room, this.locked = false, this.fit = GoFit.ok, this.fitLabel = '', this.hard = const [], this.groups = const [], this.instructorIds = const [], this.roomId});

  factory GoPlacement.fromJson(Map<String, dynamic> j) => GoPlacement(
        slotId: asInt(j['slot_id']),
        activityId: asInt(j['activity_id']),
        title: asStr(j['title']),
        day: asStr(j['day']),
        periodId: asInt(j['period_id']),
        room: asStrOrNull(j['room']),
        roomId: _intOrNull(j['room_id']),
        locked: asBool(j['locked']),
        fit: goFit(asStr(j['fit'])),
        fitLabel: asStr(j['fit_label']),
        hard: [for (final h in asMapList(j['hard'])) asStr(h['message'])],
        groups: _strs(j['groups']),
        instructorIds: _ints(j['instructor_ids']),
      );

  final int slotId;
  final int activityId;
  final String title;
  final String day;
  final int periodId;
  final String? room;
  final int? roomId;
  final bool locked;
  final GoFit fit;
  final String fitLabel;
  final List<String> hard;
  final List<String> groups;
  final List<int> instructorIds;
}

class GoActivity {
  const GoActivity({required this.id, this.title = '', this.kind = 'lecture', this.groupSize = 0, this.left = 0, this.noRoom = false, this.instructors = const []});

  factory GoActivity.fromJson(Map<String, dynamic> j) => GoActivity(
        id: asInt(j['id']),
        title: asStr(j['title']),
        kind: asStr(j['kind'], 'lecture'),
        groupSize: asInt(j['group_size']),
        left: asInt(j['left']),
        noRoom: asBool(j['no_room']),
        instructors: _strs(j['instructors']),
      );

  final int id;
  final String title;
  final String kind;
  final int groupSize;
  final int left;
  final bool noRoom;
  final List<String> instructors;
}

class GoTtGrid {
  const GoTtGrid({required this.version, this.days = const [], this.periods = const [], this.placements = const [], this.tray = const [], this.conflicts = const [], this.canEdit = false});

  factory GoTtGrid.fromJson(Map<String, dynamic> j) => GoTtGrid(
        version: GoTtVersion.fromJson(asMap(j['version'])),
        days: _strs(j['days']),
        periods: [for (final p in asMapList(j['periods'])) (id: asInt(p['id']), label: asStr(p['label']), from: asStr(p['from']), to: asStr(p['to']))],
        placements: [for (final p in asMapList(j['placements'])) GoPlacement.fromJson(p)],
        tray: [for (final t in asMapList(j['tray'])) GoActivity.fromJson(t)],
        conflicts: [for (final c in asMapList(j['conflicts'])) asStr(c['message'])],
        canEdit: asBool(j['can_edit']),
      );

  final GoTtVersion version;
  final List<String> days;
  final List<({int id, String label, String from, String to})> periods;
  final List<GoPlacement> placements;
  final List<GoActivity> tray;
  final List<String> conflicts;
  final bool canEdit;

  /// The placements in one cell of the chosen lens (null key = every placement).
  List<GoPlacement> cell(String day, int periodId) => [for (final p in placements) if (p.day == day && p.periodId == periodId) p];
}

class GoLoadRow {
  const GoLoadRow({required this.userId, this.name = '', this.rankAr = '', this.hours = 0, this.quota, this.excess = 0, this.shortfall = 0});

  factory GoLoadRow.fromJson(Map<String, dynamic> j) => GoLoadRow(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        rankAr: asStr(j['rank_ar']),
        hours: asDouble(j['hours']),
        quota: _intOrNull(j['quota']),
        excess: asDouble(j['excess']),
        shortfall: asDouble(j['shortfall']),
      );

  final int userId;
  final String name;
  final String rankAr;
  final double hours;
  final int? quota;
  final double excess;
  final double shortfall;
}

// ═════ plans ═════

class GoPlanNode {
  const GoPlanNode({required this.id, this.kind = 'initiative', this.title = '', this.unit, this.status, this.endsOn, this.late = false, this.children = const []});

  factory GoPlanNode.fromJson(Map<String, dynamic> j, {String childKey = ''}) => GoPlanNode(
        id: asInt(j['id']),
        kind: asStr(j['kind']),
        title: asStr(j['title']),
        unit: asStrOrNull(j['unit']),
        status: asStrOrNull(j['status']),
        endsOn: asStrOrNull(j['ends_on']),
        late: asBool(j['late']),
        children: childKey.isEmpty ? const [] : [for (final c in asMapList(j[childKey])) GoPlanNode.fromJson(c, childKey: childKey == 'objectives' ? 'items' : '')],
      );

  final int id;
  final String kind;
  final String title;
  final String? unit;
  final String? status;
  final String? endsOn;
  final bool late;
  final List<GoPlanNode> children;
}

class GoPlan {
  const GoPlan({required this.id, this.kind = 'executive', this.title = '', this.status = 'draft', this.lanes = const [], this.initiatives = 0, this.done = 0, this.late = 0});

  factory GoPlan.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['summary']);
    return GoPlan(
      id: asInt(j['id']),
      kind: asStr(j['kind'], 'executive'),
      title: asStr(j['title']),
      status: asStr(j['status'], 'draft'),
      lanes: [for (final g in asMapList(j['lanes'])) GoPlanNode.fromJson(g, childKey: 'objectives')],
      initiatives: asInt(s['initiatives']),
      done: asInt(s['done']),
      late: asInt(s['late']),
    );
  }

  final int id;
  final String kind;
  final String title;
  final String status;
  final List<GoPlanNode> lanes;
  final int initiatives;
  final int done;
  final int late;
}
