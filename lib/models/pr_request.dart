import '../services/locale_service.dart';

/// The six operational pillars from the DSBA PR handbook.
enum Pillar {
  publicRelationsPartnerships,
  consularVisas,
  logisticsFieldTrips,
  digitalMediaIdentity,
  eventManagement,
  printingOperations,
}

extension PillarX on Pillar {
  String get id {
    switch (this) {
      case Pillar.publicRelationsPartnerships:
        return 'public_relations_partnerships';
      case Pillar.consularVisas:
        return 'consular_visas';
      case Pillar.logisticsFieldTrips:
        return 'logistics_field_trips';
      case Pillar.digitalMediaIdentity:
        return 'digital_media_identity';
      case Pillar.eventManagement:
        return 'event_management';
      case Pillar.printingOperations:
        return 'printing_operations';
    }
  }

  String get titleAr {
    switch (this) {
      case Pillar.publicRelationsPartnerships:
        return 'العلاقات العامة والشراكات';
      case Pillar.consularVisas:
        return 'المعاملات القنصلية والتأشيرات';
      case Pillar.logisticsFieldTrips:
        return 'التخطيط واللوجستيات للرحلات';
      case Pillar.digitalMediaIdentity:
        return 'الإعلام الرقمي والهوية المؤسسية';
      case Pillar.eventManagement:
        return 'إدارة الاحتفاليات والفعاليات الكبرى';
      case Pillar.printingOperations:
        return 'وحدة تصوير الأوراق والدعم التشغيلي';
    }
  }

  String get titleEn {
    switch (this) {
      case Pillar.publicRelationsPartnerships:
        return 'PR & Partnerships';
      case Pillar.consularVisas:
        return 'Consular Affairs & Visas';
      case Pillar.logisticsFieldTrips:
        return 'Logistics & Field Trips';
      case Pillar.digitalMediaIdentity:
        return 'Digital Media & Identity';
      case Pillar.eventManagement:
        return 'Event Management';
      case Pillar.printingOperations:
        return 'Printing Center';
    }
  }

  String get titleDe {
    switch (this) {
      case Pillar.publicRelationsPartnerships:
        return 'PR & Partnerschaften';
      case Pillar.consularVisas:
        return 'Konsularische Angelegenheiten & Visa';
      case Pillar.logisticsFieldTrips:
        return 'Logistik & Ausflüge';
      case Pillar.digitalMediaIdentity:
        return 'Digitale Medien & Identität';
      case Pillar.eventManagement:
        return 'Veranstaltungsmanagement';
      case Pillar.printingOperations:
        return 'Druckzentrum';
    }
  }

  /// Locale-aware title — use this in the UI instead of titleAr/titleEn/titleDe
  /// directly, so the pillar name follows the app's current language.
  String get title {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return titleAr;
      case AppLanguage.en:
        return titleEn;
      case AppLanguage.de:
        return titleDe;
    }
  }

  String get iconAsset {
    switch (this) {
      case Pillar.publicRelationsPartnerships:
        return 'handshake';
      case Pillar.consularVisas:
        return 'passport';
      case Pillar.logisticsFieldTrips:
        return 'bus';
      case Pillar.digitalMediaIdentity:
        return 'camera';
      case Pillar.eventManagement:
        return 'celebration';
      case Pillar.printingOperations:
        return 'print';
    }
  }
}

enum RequestStatus { pending, inProgress, awaitingInfo, completed, cancelled }

extension RequestStatusX on RequestStatus {
  String get id {
    switch (this) {
      case RequestStatus.pending:
        return 'pending';
      case RequestStatus.inProgress:
        return 'in_progress';
      case RequestStatus.awaitingInfo:
        return 'awaiting_info';
      case RequestStatus.completed:
        return 'completed';
      case RequestStatus.cancelled:
        return 'cancelled';
    }
  }

  String get labelAr {
    switch (this) {
      case RequestStatus.pending:
        return 'قيد الانتظار';
      case RequestStatus.inProgress:
        return 'قيد التنفيذ';
      case RequestStatus.awaitingInfo:
        return 'بانتظار معلومات';
      case RequestStatus.completed:
        return 'مكتمل';
      case RequestStatus.cancelled:
        return 'ملغى';
    }
  }

  String get labelEn {
    switch (this) {
      case RequestStatus.pending:
        return 'Pending';
      case RequestStatus.inProgress:
        return 'In Progress';
      case RequestStatus.awaitingInfo:
        return 'Awaiting Info';
      case RequestStatus.completed:
        return 'Completed';
      case RequestStatus.cancelled:
        return 'Cancelled';
    }
  }

  String get labelDe {
    switch (this) {
      case RequestStatus.pending:
        return 'Ausstehend';
      case RequestStatus.inProgress:
        return 'In Bearbeitung';
      case RequestStatus.awaitingInfo:
        return 'Informationen ausstehend';
      case RequestStatus.completed:
        return 'Abgeschlossen';
      case RequestStatus.cancelled:
        return 'Storniert';
    }
  }

  /// Locale-aware label — use this in the UI instead of labelAr directly.
  String get label {
    switch (LocaleService.instance.language) {
      case AppLanguage.ar:
        return labelAr;
      case AppLanguage.en:
        return labelEn;
      case AppLanguage.de:
        return labelDe;
    }
  }
}

class PRRequest {
  final String requestId;
  final Pillar pillar;
  final String serviceType;
  final String title;
  final String description;
  final String requesterId;

  /// اسم المدرس مقدم الطلب (اختياري)
  final String? requesterName;
  final String? assignedToId;
  final RequestStatus status;
  final DateTime createdAt;
  final DateTime? dueDate;

  /// تاريخ إنجاز الطلب — يُستخدم لحساب الوقت المستغرق في التقرير
  final DateTime? completedAt;
  final Map<String, dynamic> dynamicFields;

  const PRRequest({
    required this.requestId,
    required this.pillar,
    required this.serviceType,
    required this.title,
    required this.description,
    required this.requesterId,
    this.requesterName,
    this.assignedToId,
    required this.status,
    required this.createdAt,
    this.dueDate,
    this.completedAt,
    this.dynamicFields = const {},
  });

  factory PRRequest.fromJson(Map<String, dynamic> json) => PRRequest(
        requestId: json['requestId'] as String,
        pillar: Pillar.values.firstWhere((p) => p.id == json['pillar']),
        serviceType: json['serviceType'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        requesterId: json['requesterId'] as String,
        requesterName: json['requesterName'] as String?,
        assignedToId: json['assignedToId'] as String?,
        status: RequestStatus.values.firstWhere((s) => s.id == json['status']),
        createdAt: DateTime.parse(json['createdAt'] as String),
        dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate']) : null,
        completedAt: json['completedAt'] != null ? DateTime.tryParse(json['completedAt']) : null,
        dynamicFields: (json['dynamicFields'] as Map<String, dynamic>?) ?? {},
      );

  Map<String, dynamic> toJson() => {
        'requestId': requestId,
        'pillar': pillar.id,
        'serviceType': serviceType,
        'title': title,
        'description': description,
        'requesterId': requesterId,
        'requesterName': requesterName,
        'assignedToId': assignedToId,
        'status': status.id,
        'createdAt': createdAt.toIso8601String(),
        'dueDate': dueDate?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'dynamicFields': dynamicFields,
      };
}
