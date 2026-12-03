import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final Map<String, dynamic>? fieldErrors;

  const ApiException(
    this.message, {
    this.statusCode = 500,
    this.fieldErrors,
  });

  @override
  String toString() => message;
}

class SumutGoApiClient {
  String baseUrl;
  String token;
  VoidCallback? onUnauthorized;

  SumutGoApiClient({
    String? initialBaseUrl,
    this.token = '',
    this.onUnauthorized,
  }) : baseUrl = _normalizeBaseUrl(initialBaseUrl ?? defaultBaseUrl());

  static String defaultBaseUrl() {
    return 'https://sumutgo-tourguides.onrender.com/api/v1';
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return defaultBaseUrl();
    return trimmed;
  }

  void setBaseUrl(String url) {
    baseUrl = _normalizeBaseUrl(url);
  }

  String get legacyBaseUrl {
    if (baseUrl.endsWith('/api/v1')) {
      return '${baseUrl.substring(0, baseUrl.length - 7)}/api/tour-guides';
    }
    return '$baseUrl/tour-guides';
  }

  Uri _buildUri(String path, [Map<String, String>? query]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$cleanPath');
    if (query == null || query.isEmpty) return uri;
    final filtered = <String, String>{};
    query.forEach((k, v) {
      if (v.trim().isNotEmpty) filtered[k] = v.trim();
    });
    return filtered.isEmpty ? uri : uri.replace(queryParameters: filtered);
  }

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool skipAuth = false,
    bool handleUnauthorized = true,
    Uri? overrideUri,
  }) async {
    final uri = overrideUri ?? _buildUri(path, query);
    final headers = <String, String>{
      'Accept': 'application/json',
    };

    if (!skipAuth && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }

    http.Response resp;
    try {
      final encoded = body != null ? jsonEncode(body) : null;
      const timeout = Duration(seconds: 30);
      switch (method.toUpperCase()) {
        case 'POST':
          resp = await http.post(uri, headers: headers, body: encoded).timeout(timeout);
          break;
        case 'PUT':
          resp = await http.put(uri, headers: headers, body: encoded).timeout(timeout);
          break;
        case 'PATCH':
          resp = await http.patch(uri, headers: headers, body: encoded).timeout(timeout);
          break;
        case 'DELETE':
          resp = await http.delete(uri, headers: headers).timeout(timeout);
          break;
        default:
          resp = await http.get(uri, headers: headers).timeout(timeout);
          break;
      }
    } catch (_) {
      throw const ApiException(
        'Tidak dapat terhubung ke server API SumutGO. Periksa koneksi atau pengaturan URL server.',
        statusCode: 0,
      );
    }

    Map<String, dynamic>? payload;
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) {
        payload = decoded;
      }
    } catch (_) {
      payload = null;
    }

    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        (payload != null && payload['status'] == 'error')) {
      final msg = (payload?['message'] ?? 'Permintaan gagal (HTTP ${resp.statusCode}).').toString();
      final errs = payload?['errors'] is Map
          ? Map<String, dynamic>.from(payload!['errors'] as Map)
          : null;
      if (resp.statusCode == 401 && handleUnauthorized) {
        onUnauthorized?.call();
      }
      throw ApiException(msg, statusCode: resp.statusCode, fieldErrors: errs);
    }

    return payload ?? {'status': 'success', 'message': 'OK', 'data': null};
  }

  // Auth
  Future<Map<String, dynamic>> login(String email, String password) {
    return request(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
      skipAuth: true,
      handleUnauthorized: false,
    );
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String passwordConfirmation,
  }) {
    return request(
      'POST',
      '/auth/register',
      body: {
        'full_name': fullName,
        'email': email,
        'phone_number': phoneNumber,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
      skipAuth: true,
      handleUnauthorized: false,
    );
  }

  Future<Map<String, dynamic>> me() => request('GET', '/auth/me');

  Future<Map<String, dynamic>> logout() =>
      request('POST', '/auth/logout', handleUnauthorized: false);

  // Guides & Master
  Future<Map<String, dynamic>> listGuides({
    int page = 1,
    int perPage = 150,
    String? status,
    int? specializationId,
    int? destinationId,
    int? languageId,
    int? minRate,
    int? maxRate,
    double? minRating,
    String? q,
    String? sort,
  }) {
    final query = <String, String>{
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    if (status != null && status != 'ALL') query['status'] = status;
    if (specializationId != null) query['specialization_id'] = specializationId.toString();
    if (destinationId != null) query['destination_id'] = destinationId.toString();
    if (languageId != null) query['language_id'] = languageId.toString();
    if (minRate != null) query['min_rate'] = minRate.toString();
    if (maxRate != null) query['max_rate'] = maxRate.toString();
    if (minRating != null) query['min_rating'] = minRating.toString();
    if (q != null && q.trim().isNotEmpty) query['q'] = q.trim();
    if (sort != null && sort.isNotEmpty) query['sort'] = sort;
    return request('GET', '/guides', query: query);
  }

  Future<Map<String, dynamic>> getGuideDetail(String identifier) {
    return request('GET', '/guides/${Uri.encodeComponent(identifier)}');
  }

  Future<Map<String, dynamic>> getMasterAll() => request('GET', '/master/all');

  Future<Map<String, dynamic>> getStats() => request('GET', '/stats');

  // Bookings
  Future<Map<String, dynamic>> listBookings({
    String? status,
    int perPage = 50,
    int? touristId,
    int? guideId,
    int? destinationId,
  }) {
    final query = <String, String>{
      'page': '1',
      'per_page': perPage.toString(),
    };
    if (status != null && status != 'ALL') query['status'] = status;
    if (touristId != null) query['tourist_id'] = touristId.toString();
    if (guideId != null) query['guide_id'] = guideId.toString();
    if (destinationId != null) query['destination_id'] = destinationId.toString();
    return request('GET', '/bookings', query: query);
  }

  Future<Map<String, dynamic>> createBooking(Map<String, dynamic> payload) {
    return request('POST', '/bookings', body: payload);
  }

  Future<Map<String, dynamic>> updateBookingStatus(
    int bookingId, {
    required String status,
    required int version,
    String? cancelReason,
  }) {
    return request('PATCH', '/bookings/$bookingId/status', body: {
      'status': status,
      'version': version,
      if (cancelReason != null && cancelReason.isNotEmpty) 'cancel_reason': cancelReason,
    });
  }

  // Booking Contacts
  Future<Map<String, dynamic>> listBookingContacts({
    int? bookingId,
    String? confirmationStatus,
    String? q,
    int perPage = 50,
  }) {
    return request('GET', '/booking-contacts', query: {
      'page': '1',
      'per_page': perPage.toString(),
      if (bookingId != null) 'booking_id': bookingId.toString(),
      if (confirmationStatus != null && confirmationStatus != 'ALL')
        'confirmation_status': confirmationStatus,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
    });
  }

  Future<Map<String, dynamic>> createBookingContact({
    required int bookingId,
    required String preferredChannel,
    required String contactPhone,
    required String inquiryMessage,
  }) {
    return request('POST', '/booking-contacts', body: {
      'booking_id': bookingId,
      'preferred_channel': preferredChannel,
      'contact_phone': contactPhone,
      'inquiry_message': inquiryMessage,
    });
  }

  Future<Map<String, dynamic>> confirmBookingContact(
    int contactId, {
    required String confirmationStatus,
    String? adminNote,
  }) {
    return request('PATCH', '/booking-contacts/$contactId/confirm', body: {
      'confirmation_status': confirmationStatus,
      'admin_note': adminNote,
    });
  }

  // Reviews
  Future<Map<String, dynamic>> createReview({
    required int bookingId,
    required int rating,
    required String reviewText,
  }) {
    return request('POST', '/reviews', body: {
      'booking_id': bookingId,
      'rating': rating,
      'review_text': reviewText,
    });
  }

  // Admin Users
  Future<Map<String, dynamic>> listUsers({
    String? isVerified,
    String? q,
    int perPage = 50,
  }) {
    return request('GET', '/users', query: {
      'page': '1',
      'per_page': perPage.toString(),
      if (isVerified != null && isVerified != 'ALL') 'is_verified': isVerified,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
    });
  }

  Future<Map<String, dynamic>> verifyUser(
    int userId, {
    required bool isVerified,
    String? verificationNote,
  }) {
    return request('PATCH', '/users/$userId/verify', body: {
      'is_verified': isVerified,
      'verification_note': verificationNote,
    });
  }

  // Legacy quick release status
  Future<Map<String, dynamic>> updateLegacyGuideStatus(String guideCode, String status) {
    final uri = Uri.parse('$legacyBaseUrl/${Uri.encodeComponent(guideCode)}/status');
    return request(
      'PUT',
      '',
      overrideUri: uri,
      body: {
        'availability_status': status,
        'status_ketersediaan': status,
      },
    );
  }

  // Transport Application API Proxy
  Future<Map<String, dynamic>> getTransportStatus() =>
      request('GET', '/transport/status', handleUnauthorized: false);

  Future<Map<String, dynamic>> getTransportModes() =>
      request('GET', '/transport/transports', handleUnauthorized: false);

  Future<Map<String, dynamic>> getTransportLokasi([Map<String, String>? query]) =>
      request('GET', '/transport/lokasi', query: query, handleUnauthorized: false);

  Future<Map<String, dynamic>> getTransportTarif(Map<String, String> query) =>
      request('GET', '/transport/tarif', query: query, handleUnauthorized: false);

  Future<Map<String, dynamic>> getTransportRekomendasiWisata(Map<String, dynamic> body) =>
      request('POST', '/transport/rekomendasi-wisata', body: body, handleUnauthorized: false);

  Future<Map<String, dynamic>> getTransportMaster(String resource, [Map<String, String>? query]) =>
      request('GET', '/transport/master/${Uri.encodeComponent(resource)}',
          query: query, handleUnauthorized: false);

  // Singgah Medan Hotel API Proxy
  Future<Map<String, dynamic>> getHotels([Map<String, String>? query]) =>
      request('GET', '/hotel/hotels', query: query, handleUnauthorized: false);

  Future<Map<String, dynamic>> getHotelDetail(int hotelId) =>
      request('GET', '/hotel/hotels/$hotelId', handleUnauthorized: false);

  Future<Map<String, dynamic>> getHotelKecamatan() =>
      request('GET', '/hotel/kecamatan', handleUnauthorized: false);

  Future<Map<String, dynamic>> getHotelReviews(int hotelId) =>
      request('GET', '/hotel/reviews',
          query: {'hotel_id': hotelId.toString()}, handleUnauthorized: false);

  // Kuliner Khas Medan API Proxy
  Future<Map<String, dynamic>> getKulinerRestoran([Map<String, String>? query]) =>
      request('GET', '/kuliner/restoran', query: query, handleUnauthorized: false);

  Future<Map<String, dynamic>> getKulinerDetail(String slug) =>
      request('GET', '/kuliner/restoran/${Uri.encodeComponent(slug)}',
          handleUnauthorized: false);

  Future<Map<String, dynamic>> getKulinerKategori() =>
      request('GET', '/kuliner/kategori', handleUnauthorized: false);

  Future<Map<String, dynamic>> getKulinerUlasan(int restoranId) =>
      request('GET', '/kuliner/ulasan',
          query: {'restoran_id': restoranId.toString()}, handleUnauthorized: false);

  // JejakSumut Wisata Public API
  static const String jejakSumutBaseUrl = 'https://api-jejaksumut.vulnera.web.id/api/v1';

  Future<Map<String, dynamic>> getJejakSumutDestinasi({
    int batas = 12,
    int halaman = 1,
    String? kataKunci,
    String? kategori,
    String? kota,
  }) {
    final q = <String, String>{
      'batas': batas.toString(),
      'halaman': halaman.toString(),
      if (kataKunci != null && kataKunci.trim().isNotEmpty) 'kata_kunci': kataKunci.trim(),
      if (kategori != null && kategori.trim().isNotEmpty) 'kategori': kategori.trim(),
      if (kota != null && kota.trim().isNotEmpty) 'kota': kota.trim(),
    };
    final uri = Uri.parse('$jejakSumutBaseUrl/destinasi').replace(queryParameters: q);
    return request('GET', '', skipAuth: true, handleUnauthorized: false, overrideUri: uri);
  }

  Future<Map<String, dynamic>> getJejakSumutDetail(String slugOrId) {
    final uri = Uri.parse('$jejakSumutBaseUrl/destinasi/${Uri.encodeComponent(slugOrId)}');
    return request('GET', '', skipAuth: true, handleUnauthorized: false, overrideUri: uri);
  }

  Future<Map<String, dynamic>> getJejakSumutKategori() {
    final uri = Uri.parse('$jejakSumutBaseUrl/kategori');
    return request('GET', '', skipAuth: true, handleUnauthorized: false, overrideUri: uri);
  }

  Future<Map<String, dynamic>> getJejakSumutKabupatenKota() {
    final uri = Uri.parse('$jejakSumutBaseUrl/kabupaten-kota');
    return request('GET', '', skipAuth: true, handleUnauthorized: false, overrideUri: uri);
  }

  // Analytics & Audit Logs
  Future<Map<String, dynamic>> getAuditLogs({
    String? entityType,
    String? action,
    int? entityId,
    int page = 1,
    int perPage = 20,
  }) {
    final query = <String, String>{
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    if (entityType != null) query['entity_type'] = entityType;
    if (action != null) query['action'] = action;
    if (entityId != null) query['entity_id'] = entityId.toString();
    return request('GET', '/audit-logs', query: query);
  }
}