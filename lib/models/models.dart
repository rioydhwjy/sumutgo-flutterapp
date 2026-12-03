int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0.0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  final s = (v?.toString() ?? '').trim().toLowerCase();
  if (s == '1' || s == 'true' || s == 't' || s == 'yes') return true;
  if (s == '0' || s == 'false' || s == 'f' || s == 'no') return false;
  return fallback;
}

class UserAccount {
  final int userId;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String role;
  final bool isActive;
  final bool isVerified;
  final String? verificationNote;
  final int bookingCount;

  const UserAccount({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.role,
    this.isActive = true,
    this.isVerified = false,
    this.verificationNote,
    this.bookingCount = 0,
  });

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      userId: _asInt(json['user_id'] ?? json['sub']),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      role: (json['role'] ?? 'wisatawan').toString().toLowerCase(),
      isActive: _asBool(json['is_active'], true),
      isVerified: _asBool(json['is_verified'], false),
      verificationNote: json['verification_note']?.toString(),
      bookingCount: _asInt(json['booking_count']),
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'full_name': fullName,
        'email': email,
        'phone_number': phoneNumber,
        'role': role,
        'is_active': isActive,
        'is_verified': isVerified,
        'verification_note': verificationNote,
        'booking_count': bookingCount,
      };

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : 'U';
    }
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  bool get isAdmin => role == 'admin';
  bool get isGuide => role == 'guide';
  bool get isTourist => role == 'wisatawan';
}

class GuideReview {
  final int reviewId;
  final int rating;
  final String reviewText;
  final String reviewerName;
  final String createdAt;

  const GuideReview({
    required this.reviewId,
    required this.rating,
    required this.reviewText,
    required this.reviewerName,
    this.createdAt = '',
  });

  factory GuideReview.fromJson(Map<String, dynamic> json) {
    return GuideReview(
      reviewId: _asInt(json['review_id']),
      rating: _asInt(json['rating'], 5),
      reviewText: (json['review_text'] ?? '').toString(),
      reviewerName: (json['reviewer_name'] ?? 'Wisatawan').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class MasterItem {
  final int id;
  final String code;
  final String name;
  final String description;

  const MasterItem({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
  });

  factory MasterItem.fromSpecialization(Map<String, dynamic> json) {
    return MasterItem(
      id: _asInt(json['specialization_id']),
      code: '',
      name: (json['specialization_name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }

  factory MasterItem.fromLanguage(Map<String, dynamic> json) {
    return MasterItem(
      id: _asInt(json['language_id']),
      code: '',
      name: (json['language_name'] ?? '').toString(),
    );
  }

  factory MasterItem.fromDestination(Map<String, dynamic> json) {
    return MasterItem(
      id: _asInt(json['destination_id']),
      code: (json['destination_code'] ?? '').toString(),
      name: (json['destination_name'] ?? '').toString(),
    );
  }

  factory MasterItem.fromCulinary(Map<String, dynamic> json) {
    return MasterItem(
      id: _asInt(json['culinary_id']),
      code: (json['culinary_code'] ?? '').toString(),
      name: (json['culinary_name'] ?? '').toString(),
    );
  }

  factory MasterItem.fromHotel(Map<String, dynamic> json) {
    return MasterItem(
      id: _asInt(json['hotel_id']),
      code: (json['hotel_code'] ?? '').toString(),
      name: (json['hotel_name'] ?? '').toString(),
    );
  }

  factory MasterItem.fromTransport(Map<String, dynamic> json) {
    return MasterItem(
      id: _asInt(json['transport_id']),
      code: (json['transport_code'] ?? '').toString(),
      name: (json['transport_name'] ?? '').toString(),
    );
  }
}

class MasterEcosystem {
  final List<MasterItem> specializations;
  final List<MasterItem> languages;
  final List<MasterItem> destinations;
  final List<MasterItem> culinaries;
  final List<MasterItem> hotels;
  final List<MasterItem> transports;
  final Map<String, dynamic>? meta;

  const MasterEcosystem({
    this.specializations = const [],
    this.languages = const [],
    this.destinations = const [],
    this.culinaries = const [],
    this.hotels = const [],
    this.transports = const [],
    this.meta,
  });

  factory MasterEcosystem.fromJson(Map<String, dynamic> json) {
    List<MasterItem> mapList(String key, MasterItem Function(Map<String, dynamic>) builder) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw.whereType<Map>().map((e) => builder(Map<String, dynamic>.from(e))).toList();
    }

    return MasterEcosystem(
      specializations: mapList('specializations', MasterItem.fromSpecialization),
      languages: mapList('languages', MasterItem.fromLanguage),
      destinations: mapList('destinations', MasterItem.fromDestination),
      culinaries: mapList('culinaries', MasterItem.fromCulinary),
      hotels: mapList('hotels', MasterItem.fromHotel),
      transports: mapList('transports', MasterItem.fromTransport),
      meta: json['meta'] != null ? Map<String, dynamic>.from(json['meta']) : null,
    );
  }
}

class TourGuide {
  final int guideId;
  final String id; // guide_code e.g. TG-001
  final String name;
  final String agency;
  final double rating;
  final int reviews;
  final String address;
  final String district;
  final double lat;
  final double lng;
  final String phone;
  final int price;
  final String status;
  final String specialization;
  final String destCode;
  final String destName;
  final int? destId;
  final String culinaryCode;
  final String culinaryName;
  final String hotelCode;
  final String hotelName;
  final String transportCode;
  final String transportName;
  final int? transportId;
  final List<String> languageNames;
  final int version;
  final List<GuideReview> recentReviews;

  const TourGuide({
    required this.guideId,
    required this.id,
    required this.name,
    required this.agency,
    required this.rating,
    required this.reviews,
    required this.address,
    required this.district,
    required this.lat,
    required this.lng,
    required this.phone,
    required this.price,
    required this.status,
    required this.specialization,
    required this.destCode,
    required this.destName,
    this.destId,
    required this.culinaryCode,
    required this.culinaryName,
    required this.hotelCode,
    required this.hotelName,
    required this.transportCode,
    required this.transportName,
    this.transportId,
    required this.languageNames,
    this.version = 1,
    this.recentReviews = const [],
  });

  factory TourGuide.fromJson(Map<String, dynamic> json) {
    final langs = <String>[];
    final rawLangNames = json['language_names'];
    if (rawLangNames is List && rawLangNames.isNotEmpty) {
      for (final item in rawLangNames) {
        if (item != null && item.toString().trim().isNotEmpty) {
          langs.add(item.toString().trim());
        }
      }
    } else if (json['languages'] is List) {
      for (final item in (json['languages'] as List)) {
        if (item is String && item.trim().isNotEmpty) {
          langs.add(item.trim());
        } else if (item is Map && item['language_name'] != null) {
          langs.add(item['language_name'].toString().trim());
        }
      }
    } else if ((json['spoken_languages'] ?? '').toString().trim().isNotEmpty) {
      langs.addAll(
        json['spoken_languages']
            .toString()
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty),
      );
    }
    if (langs.isEmpty) langs.add('Indonesia');

    final primaryDest = json['primary_destination'] is Map
        ? Map<String, dynamic>.from(json['primary_destination'] as Map)
        : <String, dynamic>{};
    final defTransport = json['default_transport'] is Map
        ? Map<String, dynamic>.from(json['default_transport'] as Map)
        : <String, dynamic>{};

    final rawReviews = json['recent_reviews'];
    final reviewsList = rawReviews is List
        ? rawReviews
            .whereType<Map>()
            .map((e) => GuideReview.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <GuideReview>[];

    final addr = (json['address'] ?? json['basecamp_address'] ?? '').toString();
    var dist = (json['district'] ?? '').toString().trim();
    if (dist.isEmpty) {
      final m = RegExp(r'Kec\.\s*([^,]+)', caseSensitive: false).firstMatch(addr);
      dist = m != null ? m.group(1)!.trim() : 'Kota Medan';
    }

    return TourGuide(
      guideId: _asInt(json['guide_id']),
      id: (json['id'] ?? json['guide_code'] ?? '').toString(),
      name: (json['name'] ?? json['guide_name'] ?? '').toString(),
      agency: (json['agency'] ?? json['agency_name'] ?? '').toString(),
      rating: _asDouble(json['rating'] ?? json['gmaps_rating'], 4.8),
      reviews: _asInt(json['reviews'] ?? json['gmaps_review_count']),
      address: addr,
      district: dist,
      lat: _asDouble(json['lat'] ?? json['latitude'], 3.5891),
      lng: _asDouble(json['lng'] ?? json['longitude'], 98.6782),
      phone: (json['phone'] ?? json['phone_number'] ?? '').toString(),
      price: _asInt(json['price'] ?? json['daily_rate_idr'], 500000),
      status: (json['status'] ?? json['availability_status'] ?? 'Tersedia').toString(),
      specialization: (json['specialization'] ??
              (json['specialization_detail'] is Map
                  ? json['specialization_detail']['name']
                  : null) ??
              'Umum')
          .toString(),
      destCode: (json['destId'] ?? primaryDest['code'] ?? '').toString(),
      destName: (json['destName'] ?? primaryDest['name'] ?? '').toString(),
      destId: primaryDest['id'] != null ? _asInt(primaryDest['id']) : null,
      culinaryCode: (json['culinaryId'] ?? '').toString(),
      culinaryName: (json['culinaryName'] ?? '').toString(),
      hotelCode: (json['hotelId'] ?? '').toString(),
      hotelName: (json['hotelName'] ?? '').toString(),
      transportCode: (json['transportId'] ?? defTransport['code'] ?? '').toString(),
      transportName: (json['transportName'] ?? defTransport['name'] ?? '').toString(),
      transportId: defTransport['id'] != null ? _asInt(defTransport['id']) : null,
      languageNames: langs,
      version: _asInt(json['version'], 1),
      recentReviews: reviewsList,
    );
  }

  TourGuide copyWith({String? status}) {
    return TourGuide(
      guideId: guideId,
      id: id,
      name: name,
      agency: agency,
      rating: rating,
      reviews: reviews,
      address: address,
      district: district,
      lat: lat,
      lng: lng,
      phone: phone,
      price: price,
      status: status ?? this.status,
      specialization: specialization,
      destCode: destCode,
      destName: destName,
      destId: destId,
      culinaryCode: culinaryCode,
      culinaryName: culinaryName,
      hotelCode: hotelCode,
      hotelName: hotelName,
      transportCode: transportCode,
      transportName: transportName,
      transportId: transportId,
      languageNames: languageNames,
      version: version,
      recentReviews: recentReviews,
    );
  }
}

class BookingRecord {
  final int bookingId;
  final String bookingCode;
  final int touristId;
  final String touristName;
  final String touristPhone;
  final bool touristVerified;
  final int guideId;
  final String guideCode;
  final String guideName;
  final String guidePhone;
  final String destinationName;
  final String transportName;
  final String startDate;
  final String endDate;
  final int durationDays;
  final int numberOfGuests;
  final int totalPriceIdr;
  final String status;
  final int version;
  final String meetingPoint;
  final String notes;
  final String cancelReason;
  final int? reviewId;
  final int? reviewRating;
  final String reviewText;
  final int contactCount;
  final String? latestContactStatus;

  const BookingRecord({
    required this.bookingId,
    required this.bookingCode,
    required this.touristId,
    required this.touristName,
    required this.touristPhone,
    required this.touristVerified,
    required this.guideId,
    required this.guideCode,
    required this.guideName,
    required this.guidePhone,
    required this.destinationName,
    required this.transportName,
    required this.startDate,
    required this.endDate,
    required this.durationDays,
    required this.numberOfGuests,
    required this.totalPriceIdr,
    required this.status,
    required this.version,
    required this.meetingPoint,
    required this.notes,
    required this.cancelReason,
    this.reviewId,
    this.reviewRating,
    this.reviewText = '',
    this.contactCount = 0,
    this.latestContactStatus,
  });

  factory BookingRecord.fromJson(Map<String, dynamic> json) {
    return BookingRecord(
      bookingId: _asInt(json['booking_id']),
      bookingCode: (json['booking_code'] ?? '').toString(),
      touristId: _asInt(json['tourist_id']),
      touristName: (json['tourist_name'] ?? '').toString(),
      touristPhone: (json['tourist_phone'] ?? '').toString(),
      touristVerified: _asBool(json['tourist_verified']),
      guideId: _asInt(json['guide_id']),
      guideCode: (json['guide_code'] ?? '').toString(),
      guideName: (json['guide_name'] ?? '').toString(),
      guidePhone: (json['guide_phone'] ?? '').toString(),
      destinationName: (json['destination_name'] ?? '-').toString(),
      transportName: (json['transport_name'] ?? '-').toString(),
      startDate: (json['start_date'] ?? '').toString(),
      endDate: (json['end_date'] ?? '').toString(),
      durationDays: _asInt(json['duration_days'], 1),
      numberOfGuests: _asInt(json['number_of_guests'], 1),
      totalPriceIdr: _asInt(json['total_price_idr']),
      status: (json['status'] ?? 'pending').toString(),
      version: _asInt(json['version'], 1),
      meetingPoint: (json['meeting_point'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      cancelReason: (json['cancel_reason'] ?? '').toString(),
      reviewId: json['review_id'] != null ? _asInt(json['review_id']) : null,
      reviewRating: json['review_rating'] != null ? _asInt(json['review_rating']) : null,
      reviewText: (json['review_text'] ?? '').toString(),
      contactCount: _asInt(json['contact_count']),
      latestContactStatus: json['latest_contact_status']?.toString(),
    );
  }
}

class BookingContact {
  final int contactId;
  final int bookingId;
  final String bookingCode;
  final String touristName;
  final String touristPhone;
  final String guideName;
  final String guidePhone;
  final String contactPhone;
  final String preferredChannel;
  final String senderRole;
  final String inquiryMessage;
  final String confirmationStatus;
  final String? adminNote;

  const BookingContact({
    required this.contactId,
    required this.bookingId,
    required this.bookingCode,
    required this.touristName,
    required this.touristPhone,
    required this.guideName,
    required this.guidePhone,
    required this.contactPhone,
    required this.preferredChannel,
    required this.senderRole,
    required this.inquiryMessage,
    required this.confirmationStatus,
    this.adminNote,
  });

  factory BookingContact.fromJson(Map<String, dynamic> json) {
    return BookingContact(
      contactId: _asInt(json['contact_id']),
      bookingId: _asInt(json['booking_id']),
      bookingCode: (json['booking_code'] ?? '').toString(),
      touristName: (json['tourist_name'] ?? '').toString(),
      touristPhone: (json['tourist_phone'] ?? '').toString(),
      guideName: (json['guide_name'] ?? '').toString(),
      guidePhone: (json['guide_phone'] ?? '').toString(),
      contactPhone: (json['contact_phone'] ?? '').toString(),
      preferredChannel: (json['preferred_channel'] ?? 'whatsapp').toString(),
      senderRole: (json['sender_role'] ?? 'wisatawan').toString(),
      inquiryMessage: (json['inquiry_message'] ?? '').toString(),
      confirmationStatus: (json['confirmation_status'] ?? 'unverified').toString(),
      adminNote: json['admin_note']?.toString(),
    );
  }
}

class ExternalTransportEstimate {
  final String source;
  final String label;
  final int cost;
  final String note;
  final String pickup;

  const ExternalTransportEstimate({
    required this.source,
    required this.label,
    required this.cost,
    this.note = '',
    this.pickup = '',
  });
}

List<Map<String, dynamic>> extractApiList(dynamic data, [List<String> keys = const []]) {
  if (data is List) {
    return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
  if (data is Map) {
    for (final k in keys) {
      final v = data[k];
      if (v is List) {
        return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    }
    for (final k in ['data', 'items', 'rows', 'results', 'list']) {
      final v = data[k];
      if (v is List) {
        return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    }
  }
  return [];
}
