import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/sumutgo_theme.dart';

class SumutGoState extends ChangeNotifier {
  static const String _tokenKey = 'sumutgo_jwt_token';
  static const String _userKey = 'sumutgo_user';
  static const String _baseUrlKey = 'sumutgo_api_base_url';
  static const String _favsKey = 'sumutgo_favorites';

  late final SumutGoApiClient api;

  SumutGoState() {
    api = SumutGoApiClient(onUnauthorized: _handleUnauthorized);
  }

  // Navigation & View State
  int activeTabIndex = 0; // 0: Directory, 1: Map, 2: Planner, 3: Analytics
  String viewMode = 'cards'; // 'cards' | 'table'
  String ecoTab = 'destinations'; // 'destinations' | 'culinaries' | 'hotels' | 'transports'

  // Connection & Auth State
  bool isInitialized = false;
  bool isLoadingCatalog = false;
  bool isOfflineFallback = false;
  bool isServerReachable = false;
  bool requiresAuthForSync = false;
  bool isDemoOfflineSession = false;
  UserAccount? currentUser;
  String token = '';
  String? toastMessage;
  String toastTone = 'success'; // 'success' | 'info' | 'error'

  // Data
  List<TourGuide> guides = [];
  MasterEcosystem master = const MasterEcosystem();

  // Directory Filters
  String search = '';
  String specFilter = 'ALL';
  String statusFilter = 'ALL';
  String langFilter = 'ALL';
  String districtFilter = 'ALL';
  String sortOrder = 'id_asc';
  int maxPrice = 850000;
  int minGuidePrice = 250000;
  int maxGuidePrice = 850000;
  bool onlyFavorites = false;

  Set<String> favorites = {'TG-001', 'TG-013'};
  List<String> compareList = ['TG-001', 'TG-013'];

  // Map State
  double refLat = 3.5612;
  double refLng = 98.6564;
  String refLabel = 'Politeknik Negeri Medan';
  String? selectedMapGuideId;
  bool mapOnlyAvailable = true;

  // Planner State
  String planGuideId = 'TG-001';
  int planDays = 3;
  int planPax = 4;
  String planHotelTier = 'partner';
  String planTransportMode = 'partner';
  ExternalTransportEstimate? appliedExternalTransport;
  int? prefillTarifAsalNodeId;

  // Favorit Wisata Match Banner (from JejakSumut random/map selection)
  String? favoritMatchWisataName;
  List<String> _favoritMatchKeywords = const [];

  // Local offline demo bookings & contacts (used ONLY when isDemoOfflineSession == true)
  final List<BookingRecord> _offlineDemoBookings = [];
  final List<BookingContact> _offlineDemoContacts = [];
  int _offlineSeq = 1;

  bool get isAuthenticated => currentUser != null && token.isNotEmpty;

  String get apiBaseUrl => api.baseUrl;

  Future<void> init({bool skipNetworkSync = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_baseUrlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        api.setBaseUrl(savedUrl);
      }

      final savedFavs = prefs.getStringList(_favsKey);
      if (savedFavs != null) {
        favorites = savedFavs.toSet();
      }

      final savedToken = prefs.getString(_tokenKey) ?? '';
      final savedUserRaw = prefs.getString(_userKey);
      if (savedToken.isNotEmpty && savedUserRaw != null) {
        try {
          final decoded = jsonDecode(savedUserRaw);
          if (decoded is Map<String, dynamic>) {
            token = savedToken;
            api.token = savedToken;
            currentUser = UserAccount.fromJson(decoded);
            isDemoOfflineSession = savedToken.startsWith('DEMO_OFFLINE_');
          }
        } catch (_) {
          await _clearSessionStorage();
        }
      }
    } catch (_) {
      // Ignore SharedPreferences errors in constrained test environments
    }

    await _loadSeedFallback();
    isInitialized = true;
    notifyListeners();

    if (!skipNetworkSync) {
      // Sync live catalog + verify session in background
      await syncCatalogFromApi(silent: true);
      if (token.isNotEmpty && !isDemoOfflineSession) {
        await _syncAuthMe();
      }
    }
  }

  Future<void> _loadSeedFallback() async {
    try {
      final raw = await rootBundle.loadString('assets/data/seed_fallback.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final masterJson = decoded['master'];
      if (masterJson is Map<String, dynamic>) {
        master = MasterEcosystem.fromJson(masterJson);
      }
      final guidesJson = decoded['guides'];
      if (guidesJson is List) {
        guides = guidesJson
            .whereType<Map>()
            .map((e) => TourGuide.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _recalculatePriceBounds();
      }
    } catch (e) {
      debugPrint('Failed loading seed fallback: $e');
    }
  }

  void _recalculatePriceBounds() {
    if (guides.isEmpty) return;
    final prices = guides.map((g) => g.price).toList();
    final minP = prices.reduce((a, b) => a < b ? a : b);
    final maxP = prices.reduce((a, b) => a > b ? a : b);
    minGuidePrice = (minP ~/ 25000) * 25000;
    maxGuidePrice = ((maxP + 24999) ~/ 25000) * 25000;
    if (maxPrice < minGuidePrice || maxPrice == 850000) {
      maxPrice = maxGuidePrice;
    }
    if (!guides.any((g) => g.id == planGuideId) && guides.isNotEmpty) {
      planGuideId = guides.first.id;
    }
  }

  Future<bool> syncCatalogFromApi({bool silent = false}) async {
    isLoadingCatalog = true;
    if (!silent) notifyListeners();
    try {
      final results = await Future.wait([
        api.listGuides(page: 1, perPage: 150),
        api.getMasterAll(),
      ]);
      final guidesResp = results[0];
      final masterResp = results[1];

      final rawGuides = guidesResp['data'];
      if (rawGuides is List && rawGuides.isNotEmpty) {
        guides = rawGuides
            .whereType<Map>()
            .map((e) => TourGuide.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _recalculatePriceBounds();
      }
      final rawMaster = masterResp['data'];
      if (rawMaster is Map<String, dynamic>) {
        master = MasterEcosystem.fromJson(rawMaster);
      }
      isOfflineFallback = false;
      isServerReachable = true;
      requiresAuthForSync = false;
      isLoadingCatalog = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      isOfflineFallback = true;
      if (e.statusCode == 401 || e.statusCode == 403) {
        // Server responded normally, but catalog endpoints require JWT login
        isServerReachable = true;
        requiresAuthForSync = true;
      } else {
        isServerReachable = e.statusCode > 0 && e.statusCode < 500;
        requiresAuthForSync = false;
      }
      isLoadingCatalog = false;
      notifyListeners();
      return false;
    } catch (_) {
      isOfflineFallback = true;
      isServerReachable = false;
      requiresAuthForSync = false;
      isLoadingCatalog = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> _syncAuthMe() async {
    try {
      final resp = await api.me();
      final data = resp['data'];
      if (data is Map<String, dynamic>) {
        currentUser = UserAccount.fromJson(data);
        await _persistSession();
        notifyListeners();
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearSessionStorage();
        notifyListeners();
      }
    } catch (_) {
      // Keep cached user when offline
    }
  }

  Future<void> _persistSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      if (currentUser != null) {
        await prefs.setString(_userKey, jsonEncode(currentUser!.toJson()));
      }
    } catch (_) {}
  }

  Future<void> _clearSessionStorage() async {
    token = '';
    api.token = '';
    currentUser = null;
    isDemoOfflineSession = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
    } catch (_) {}
  }

  void _handleUnauthorized() {
    if (isAuthenticated) {
      _clearSessionStorage();
      notifyListeners();
    }
  }

  Future<void> setApiBaseUrl(String newUrl) async {
    api.setBaseUrl(newUrl);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_baseUrlKey, api.baseUrl);
    } catch (_) {}
    await syncCatalogFromApi();
    notifyListeners();
  }

  // Auth Actions
  Future<void> login(String email, String password) async {
    final resp = await api.login(email.trim().toLowerCase(), password);
    final data = resp['data'] as Map<String, dynamic>?;
    final newToken = (data?['token'] ?? '').toString();
    final userMap = data?['user'];
    if (newToken.isEmpty || userMap is! Map<String, dynamic>) {
      throw const ApiException('Respons login dari server tidak lengkap.');
    }

    token = newToken;
    api.token = newToken;
    currentUser = UserAccount.fromJson(userMap);
    isDemoOfflineSession = false;
    isServerReachable = true;
    requiresAuthForSync = false;
    await _persistSession();
    notifyListeners();
    await _syncAuthMe();
    await syncCatalogFromApi(silent: true);
  }

  Future<void> loginDemoOffline(String email) async {
    final lower = email.trim().toLowerCase();
    UserAccount user;
    if (lower == 'admin@sumutgo.id') {
      user = const UserAccount(
        userId: 1,
        fullName: 'Administrator SUMUT GO',
        email: 'admin@sumutgo.id',
        phoneNumber: '628116000001',
        role: 'admin',
        isVerified: true,
      );
    } else if (lower == 'horas@guide.id') {
      user = const UserAccount(
        userId: 4,
        fullName: 'Horas Parlindungan Siahaan',
        email: 'horas@guide.id',
        phoneNumber: '6281260114501',
        role: 'guide',
        isVerified: true,
      );
    } else {
      user = const UserAccount(
        userId: 2,
        fullName: 'Budi Santoso',
        email: 'budi@wisatawan.id',
        phoneNumber: '6281234567890',
        role: 'wisatawan',
        isVerified: true,
      );
    }
    token = 'DEMO_OFFLINE_${user.role.toUpperCase()}';
    api.token = token;
    currentUser = user;
    isDemoOfflineSession = true;
    isOfflineFallback = true;
    await _persistSession();
    notifyListeners();
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String passwordConfirmation,
  }) async {
    final normalizedPhone = SumutFormatters.toPhoneDigits(phoneNumber);
    final resp = await api.register(
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      phoneNumber: normalizedPhone,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
    final data = resp['data'] as Map<String, dynamic>?;
    final newToken = (data?['token'] ?? '').toString();
    final userMap = data?['user'];
    if (newToken.isEmpty || userMap is! Map<String, dynamic>) {
      throw const ApiException('Respons pendaftaran tidak lengkap.');
    }

    token = newToken;
    api.token = newToken;
    currentUser = UserAccount.fromJson(userMap);
    isDemoOfflineSession = false;
    isServerReachable = true;
    requiresAuthForSync = false;
    await _persistSession();
    notifyListeners();
    await syncCatalogFromApi(silent: true);
  }

  Future<void> logout() async {
    if (token.isNotEmpty && !isDemoOfflineSession) {
      try {
        await api.logout();
      } catch (_) {}
    }
    await _clearSessionStorage();
    await _loadSeedFallback();
    isOfflineFallback = true;
    requiresAuthForSync = isServerReachable;
    notifyListeners();
  }

  // Navigation & Filters
  void switchTab(int index) {
    activeTabIndex = index;
    notifyListeners();
  }

  void setViewMode(String mode) {
    viewMode = mode;
    notifyListeners();
  }

  void setEcoTab(String tab) {
    ecoTab = tab;
    notifyListeners();
  }

  void setSearch(String val) {
    search = val;
    notifyListeners();
  }

  void setSpecFilter(String val) {
    specFilter = val;
    notifyListeners();
  }

  void setStatusFilter(String val) {
    statusFilter = val;
    notifyListeners();
  }

  void setLangFilter(String val) {
    langFilter = val;
    notifyListeners();
  }

  void setDistrictFilter(String val) {
    districtFilter = val;
    notifyListeners();
  }

  void setSortOrder(String val) {
    sortOrder = val;
    notifyListeners();
  }

  void setMaxPrice(int val) {
    maxPrice = val;
    notifyListeners();
  }

  void toggleOnlyFavorites() {
    onlyFavorites = !onlyFavorites;
    activeTabIndex = 0;
    notifyListeners();
  }

  Future<void> toggleFavorite(String guideCode) async {
    if (favorites.contains(guideCode)) {
      favorites.remove(guideCode);
    } else {
      favorites.add(guideCode);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_favsKey, favorites.toList());
    } catch (_) {}
  }

  void toggleCompare(String guideCode) {
    if (compareList.contains(guideCode)) {
      compareList.remove(guideCode);
    } else {
      if (compareList.length >= 3) {
        compareList.removeAt(0);
      }
      compareList.add(guideCode);
    }
    notifyListeners();
  }

  void clearCompare() {
    compareList.clear();
    notifyListeners();
  }

  void resetFilters() {
    search = '';
    specFilter = 'ALL';
    statusFilter = 'ALL';
    langFilter = 'ALL';
    districtFilter = 'ALL';
    sortOrder = 'id_asc';
    maxPrice = maxGuidePrice;
    onlyFavorites = false;
    favoritMatchWisataName = null;
    _favoritMatchKeywords = const [];
    notifyListeners();
  }

  void filterByQuickSearch(String query) {
    resetFilters();
    search = query;
    activeTabIndex = 0;
    notifyListeners();
  }

  void filterByWisataFavorite(String wisataName, List<String> keywords) {
    resetFilters();
    favoritMatchWisataName = wisataName;
    _favoritMatchKeywords = keywords
        .map((k) => k.trim().toLowerCase())
        .where((k) => k.length >= 3)
        .toList();
    activeTabIndex = 0;
    notifyListeners();
  }

  void clearFavoritMatch() {
    favoritMatchWisataName = null;
    _favoritMatchKeywords = const [];
    notifyListeners();
  }

  List<String> get availableDistricts {
    final set = guides
        .map((g) => g.district)
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return set;
  }

  List<TourGuide> get filteredGuides {
    final q = search.trim().toLowerCase();
    final list = guides.where((g) {
      if (onlyFavorites && !favorites.contains(g.id)) return false;
      if (specFilter != 'ALL' && g.specialization != specFilter) return false;
      if (statusFilter != 'ALL' && g.status != statusFilter) return false;
      if (langFilter != 'ALL' && !g.languageNames.contains(langFilter)) return false;
      if (districtFilter != 'ALL' && g.district != districtFilter) return false;
      if (g.price > maxPrice) return false;
      if (_favoritMatchKeywords.isNotEmpty) {
        final hay = [
          g.destName,
          g.destCode,
          g.specialization,
          g.district,
          g.address,
        ].join(' ').toLowerCase();
        if (!_favoritMatchKeywords.any((kw) => hay.contains(kw))) return false;
      }
      if (q.isNotEmpty) {
        final hay = [
          g.id,
          g.name,
          g.agency,
          g.district,
          g.address,
          g.specialization,
          g.destCode,
          g.destName,
          g.culinaryCode,
          g.culinaryName,
          g.hotelCode,
          g.hotelName,
          g.transportCode,
          g.transportName,
          g.languageNames.join(' '),
        ].join(' ').toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      switch (sortOrder) {
        case 'rating_desc':
          return b.rating.compareTo(a.rating);
        case 'reviews_desc':
          return b.reviews.compareTo(a.reviews);
        case 'price_asc':
          return a.price.compareTo(b.price);
        case 'price_desc':
          return b.price.compareTo(a.price);
        default:
          return a.id.compareTo(b.id);
      }
    });
    return list;
  }

  TourGuide? findGuide(String idOrCode) {
    for (final g in guides) {
      if (g.id == idOrCode || g.guideId.toString() == idOrCode) {
        return g;
      }
    }
    return null;
  }

  // Map Actions
  void setMapReference(double lat, double lng, String label) {
    refLat = lat;
    refLng = lng;
    refLabel = label;
    selectedMapGuideId = null;
    notifyListeners();
  }

  void setSelectedMapGuide(String? guideCode) {
    selectedMapGuideId = guideCode;
    notifyListeners();
  }

  void setMapOnlyAvailable(bool val) {
    mapOnlyAvailable = val;
    notifyListeners();
  }

  List<({TourGuide guide, double distanceKm})> get rankedMapGuides {
    final list = guides
        .where((g) => !mapOnlyAvailable || g.status == 'Tersedia')
        .map((g) => (
              guide: g,
              distanceKm: SumutFormatters.haversineKm(refLat, refLng, g.lat, g.lng),
            ))
        .toList();
    list.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return list;
  }

  // Planner Actions
  void updatePlanner({
    String? guideId,
    int? days,
    int? pax,
    String? hotelTier,
    String? transportMode,
  }) {
    if (guideId != null) planGuideId = guideId;
    if (days != null) planDays = days.clamp(1, 14);
    if (pax != null) planPax = pax.clamp(1, 45);
    if (hotelTier != null) planHotelTier = hotelTier;
    if (transportMode != null) planTransportMode = transportMode;
    notifyListeners();
  }

  void applyExternalTransportEstimate(ExternalTransportEstimate estimate) {
    appliedExternalTransport = estimate;
    planTransportMode = 'public_api';
    notifyListeners();
  }

  void clearAppliedExternalTransport() {
    appliedExternalTransport = null;
    if (planTransportMode == 'public_api') {
      planTransportMode = 'partner';
    }
    notifyListeners();
  }

  void openPlannerWithTarifNode(int nodeId) {
    prefillTarifAsalNodeId = nodeId;
    activeTabIndex = 2;
    notifyListeners();
  }

  void clearPrefillTarifNode() {
    prefillTarifAsalNodeId = null;
  }

  // Guide Detail Fetch
  Future<TourGuide?> fetchGuideDetail(String guideCode) async {
    final existing = findGuide(guideCode);
    if (isDemoOfflineSession) return existing;
    try {
      final resp = await api.getGuideDetail(guideCode);
      final data = resp['data'];
      if (data is Map<String, dynamic>) {
        final fresh = TourGuide.fromJson(data);
        final idx = guides.indexWhere((g) => g.id == fresh.id);
        if (idx >= 0) {
          guides[idx] = fresh;
          notifyListeners();
        }
        return fresh;
      }
    } catch (_) {}
    return existing;
  }

  // Booking Actions
  Future<BookingRecord> createBooking({
    required TourGuide guide,
    required String startDate,
    required String endDate,
    required int guests,
    int? destinationId,
    int? transportId,
    String? meetingPoint,
    String? notes,
  }) async {
    if (isDemoOfflineSession) {
      final diff = SumutFormatters.diffDaysYmd(startDate, endDate);
      final days = (diff < 0 ? 0 : diff) + 1;
      final id = _offlineSeq++;
      final destName = destinationId != null
          ? master.destinations
              .firstWhere((d) => d.id == destinationId,
                  orElse: () => MasterItem(id: 0, code: '', name: guide.destName))
              .name
          : guide.destName;
      final transName = transportId != null
          ? master.transports
              .firstWhere((t) => t.id == transportId,
                  orElse: () => MasterItem(id: 0, code: '', name: guide.transportName))
              .name
          : guide.transportName;

      final rec = BookingRecord(
        bookingId: id,
        bookingCode: 'SGO-DEMO-${id.toString().padLeft(4, '0')}',
        touristId: currentUser?.userId ?? 2,
        touristName: currentUser?.fullName ?? 'Wisatawan Demo',
        touristPhone: currentUser?.phoneNumber ?? '6281234567890',
        touristVerified: currentUser?.isVerified ?? true,
        guideId: guide.guideId,
        guideCode: guide.id,
        guideName: guide.name,
        guidePhone: guide.phone,
        destinationName: destName,
        transportName: transName,
        startDate: startDate,
        endDate: endDate,
        durationDays: days,
        numberOfGuests: guests,
        totalPriceIdr: guide.price * days,
        status: 'pending',
        version: 1,
        meetingPoint: (meetingPoint ?? '').isNotEmpty ? meetingPoint! : guide.address,
        notes: notes ?? '',
        cancelReason: '',
      );
      _offlineDemoBookings.insert(0, rec);
      return rec;
    }

    final payload = <String, dynamic>{
      'guide_id': guide.guideId,
      'start_date': startDate,
      'end_date': endDate,
      'number_of_guests': guests,
      'destination_id': ?destinationId,
      'transport_id': ?transportId,
      if (meetingPoint != null && meetingPoint.trim().isNotEmpty)
        'meeting_point': meetingPoint.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    final resp = await api.createBooking(payload);
    final data = resp['data'] as Map<String, dynamic>? ?? {};
    final created = BookingRecord.fromJson(data);
    await fetchGuideDetail(guide.id);
    return created;
  }

  Future<List<BookingRecord>> fetchBookings({String status = 'ALL'}) async {
    if (isDemoOfflineSession) {
      if (status == 'ALL') return List.of(_offlineDemoBookings);
      return _offlineDemoBookings
          .where((b) => b.status.toLowerCase() == status.toLowerCase())
          .toList();
    }
    final resp = await api.listBookings(status: status);
    final rows = resp['data'] as List? ?? [];
    return rows
        .whereType<Map>()
        .map((e) => BookingRecord.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> updateBookingStatus({
    required int bookingId,
    required String status,
    required int version,
    String? cancelReason,
  }) async {
    if (isDemoOfflineSession) {
      final idx = _offlineDemoBookings.indexWhere((b) => b.bookingId == bookingId);
      if (idx >= 0) {
        final b = _offlineDemoBookings[idx];
        _offlineDemoBookings[idx] = BookingRecord(
          bookingId: b.bookingId,
          bookingCode: b.bookingCode,
          touristId: b.touristId,
          touristName: b.touristName,
          touristPhone: b.touristPhone,
          touristVerified: b.touristVerified,
          guideId: b.guideId,
          guideCode: b.guideCode,
          guideName: b.guideName,
          guidePhone: b.guidePhone,
          destinationName: b.destinationName,
          transportName: b.transportName,
          startDate: b.startDate,
          endDate: b.endDate,
          durationDays: b.durationDays,
          numberOfGuests: b.numberOfGuests,
          totalPriceIdr: b.totalPriceIdr,
          status: status,
          version: b.version + 1,
          meetingPoint: b.meetingPoint,
          notes: b.notes,
          cancelReason: cancelReason ?? b.cancelReason,
          reviewId: b.reviewId,
          reviewRating: b.reviewRating,
          reviewText: b.reviewText,
          contactCount: b.contactCount,
          latestContactStatus: b.latestContactStatus,
        );
      }
      return;
    }

    await api.updateBookingStatus(
      bookingId,
      status: status,
      version: version,
      cancelReason: cancelReason,
    );
  }

  Future<void> submitReview({
    required int bookingId,
    required int rating,
    required String reviewText,
  }) async {
    if (isDemoOfflineSession) {
      final idx = _offlineDemoBookings.indexWhere((b) => b.bookingId == bookingId);
      if (idx >= 0) {
        final b = _offlineDemoBookings[idx];
        _offlineDemoBookings[idx] = BookingRecord(
          bookingId: b.bookingId,
          bookingCode: b.bookingCode,
          touristId: b.touristId,
          touristName: b.touristName,
          touristPhone: b.touristPhone,
          touristVerified: b.touristVerified,
          guideId: b.guideId,
          guideCode: b.guideCode,
          guideName: b.guideName,
          guidePhone: b.guidePhone,
          destinationName: b.destinationName,
          transportName: b.transportName,
          startDate: b.startDate,
          endDate: b.endDate,
          durationDays: b.durationDays,
          numberOfGuests: b.numberOfGuests,
          totalPriceIdr: b.totalPriceIdr,
          status: b.status,
          version: b.version,
          meetingPoint: b.meetingPoint,
          notes: b.notes,
          cancelReason: b.cancelReason,
          reviewId: bookingId,
          reviewRating: rating,
          reviewText: reviewText,
          contactCount: b.contactCount,
          latestContactStatus: b.latestContactStatus,
        );
      }
      return;
    }

    await api.createReview(
      bookingId: bookingId,
      rating: rating,
      reviewText: reviewText,
    );
  }

  Future<List<BookingContact>> fetchBookingContacts({
    int? bookingId,
    String? confirmationStatus,
    String? q,
  }) async {
    if (isDemoOfflineSession) {
      return _offlineDemoContacts.where((c) {
        if (bookingId != null && c.bookingId != bookingId) return false;
        if (confirmationStatus != null &&
            confirmationStatus != 'ALL' &&
            c.confirmationStatus != confirmationStatus) {
          return false;
        }
        return true;
      }).toList();
    }
    final resp = await api.listBookingContacts(
      bookingId: bookingId,
      confirmationStatus: confirmationStatus,
      q: q,
    );
    final rows = resp['data'] as List? ?? [];
    return rows
        .whereType<Map>()
        .map((e) => BookingContact.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> createBookingContact({
    required int bookingId,
    required String preferredChannel,
    required String contactPhone,
    required String inquiryMessage,
  }) async {
    if (isDemoOfflineSession) {
      final b = _offlineDemoBookings.firstWhere(
        (x) => x.bookingId == bookingId,
        orElse: () => BookingRecord(
          bookingId: bookingId,
          bookingCode: 'SGO-DEMO',
          touristId: 2,
          touristName: currentUser?.fullName ?? 'Wisatawan',
          touristPhone: contactPhone,
          touristVerified: true,
          guideId: 1,
          guideCode: 'TG-001',
          guideName: 'Horas Parlindungan Siahaan',
          guidePhone: '6281260114501',
          destinationName: 'Tjong A Fie Mansion',
          transportName: 'Innova Reborn',
          startDate: SumutFormatters.todayYmd(),
          endDate: SumutFormatters.todayYmd(),
          durationDays: 1,
          numberOfGuests: 2,
          totalPriceIdr: 550000,
          status: 'pending',
          version: 1,
          meetingPoint: '',
          notes: '',
          cancelReason: '',
        ),
      );
      _offlineDemoContacts.insert(
        0,
        BookingContact(
          contactId: _offlineSeq++,
          bookingId: bookingId,
          bookingCode: b.bookingCode,
          touristName: b.touristName,
          touristPhone: b.touristPhone,
          guideName: b.guideName,
          guidePhone: b.guidePhone,
          contactPhone: SumutFormatters.toPhoneDigits(contactPhone),
          preferredChannel: preferredChannel,
          senderRole: currentUser?.role ?? 'wisatawan',
          inquiryMessage: inquiryMessage,
          confirmationStatus: 'unverified',
        ),
      );
      return;
    }

    await api.createBookingContact(
      bookingId: bookingId,
      preferredChannel: preferredChannel,
      contactPhone: contactPhone,
      inquiryMessage: inquiryMessage,
    );
  }

  // Admin Helpers
  Future<List<UserAccount>> fetchAdminUsers({String? isVerified, String? q}) async {
    if (isDemoOfflineSession) {
      return const [
        UserAccount(
          userId: 1,
          fullName: 'Administrator SUMUT GO',
          email: 'admin@sumutgo.id',
          phoneNumber: '628116000001',
          role: 'admin',
          isVerified: true,
          bookingCount: 0,
        ),
        UserAccount(
          userId: 2,
          fullName: 'Budi Santoso',
          email: 'budi@wisatawan.id',
          phoneNumber: '6281234567890',
          role: 'wisatawan',
          isVerified: true,
          bookingCount: 1,
        ),
        UserAccount(
          userId: 4,
          fullName: 'Horas Parlindungan Siahaan',
          email: 'horas@guide.id',
          phoneNumber: '6281260114501',
          role: 'guide',
          isVerified: true,
          bookingCount: 2,
        ),
      ];
    }
    final resp = await api.listUsers(isVerified: isVerified, q: q);
    final rows = resp['data'] as List? ?? [];
    return rows
        .whereType<Map>()
        .map((e) => UserAccount.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> verifyUser(int userId, bool isVerified, String? note) async {
    if (isDemoOfflineSession) return;
    await api.verifyUser(userId, isVerified: isVerified, verificationNote: note);
  }

  Future<void> confirmContact(int contactId, String status, String? note) async {
    if (isDemoOfflineSession) return;
    await api.confirmBookingContact(contactId, confirmationStatus: status, adminNote: note);
  }

  Future<void> releaseGuideStatus(String guideCode) async {
    if (!isDemoOfflineSession) {
      await api.updateLegacyGuideStatus(guideCode, 'Tersedia');
    }
    final idx = guides.indexWhere((g) => g.id == guideCode);
    if (idx >= 0) {
      guides[idx] = guides[idx].copyWith(status: 'Tersedia');
      notifyListeners();
    }
  }

  // External Communication Utilities
  static Future<bool> openWhatsApp(String rawPhone, {String message = ''}) async {
    final digits = SumutFormatters.toPhoneDigits(rawPhone);
    if (digits.isEmpty) return false;
    final encoded = Uri.encodeComponent(message);
    final url = encoded.isEmpty
        ? Uri.parse('https://wa.me/$digits')
        : Uri.parse('https://wa.me/$digits?text=$encoded');
    return launchUrl(url, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openDialer(String rawPhone) async {
    final digits = SumutFormatters.toPhoneDigits(rawPhone);
    if (digits.isEmpty) return false;
    return launchUrl(Uri.parse('tel:+$digits'));
  }
}
