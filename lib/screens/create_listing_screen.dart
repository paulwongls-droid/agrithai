import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/app_colors.dart';
import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/listing_service.dart';
import '../services/listing_translation_service.dart';
import '../services/storage_service.dart';
import '../utils/image_upload_preprocess.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/app_form_widgets.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/localized_location_widgets.dart';

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key});

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  static const String _pricingModeFixed = 'fixed';
  static const String _pricingModeNegotiable = 'negotiable';

  final ListingService _listingService = ListingService();
  final StorageService _storageService = StorageService();
  final AuthService _authService = AuthService();
  final ImagePicker _imagePicker = ImagePicker();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _customQuantityUnitController =
      TextEditingController();
  final TextEditingController _sellerLineController = TextEditingController();

  UserModel? _user;
  ListingModel? _editingListing;
  String? _selectedCategory;
  String? _selectedSubCategory;
  String? _selectedPriceUnit;
  String? _selectedQuantityUnit;
  String? _selectedProvince;
  String? _selectedAmphoe;
  String? _selectedRegion;

  /// When true, saved [ListingModel.priceUnit] is [negotiablePriceUnitThai] (offers enabled).
  bool _listingNegotiable = false;
  bool _autoDeductEnabled = false;

  final List<Uint8List> _pickedImages = <Uint8List>[];
  final List<String> _existingImageUrls = <String>[];
  bool _isSaving = false;
  String? _saveStatusMessage;
  static const Duration _uiSaveTimeout = Duration(seconds: 40);

  @override
  void initState() {
    super.initState();
    _selectedPriceUnit = coercePriceUnitForCategory(null, null);
    _selectedQuantityUnit = listingQuantityUnits.first;
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveUser());
  }

  /// Prefills LINE from profile on **create** only; edit keeps listing snapshot.
  void _prefillSellerLineFromProfile(UserModel user) {
    if (_editingListing != null) return;
    if (_sellerLineController.text.trim().isNotEmpty) return;
    final String line = user.lineId.trim();
    if (line.isEmpty) return;
    _sellerLineController.text = line;
  }

  Future<void> _resolveUser() async {
    final Object? args = ModalRoute.of(context)?.settings.arguments;
    if (args is UserModel) {
      _prefillSellerLineFromProfile(args);
      if (mounted) setState(() => _user = args);
      return;
    }
    if (args is Map<String, dynamic>) {
      UserModel? user = args['user'] is UserModel
          ? args['user'] as UserModel
          : null;
      final ListingModel? listing = args['listing'] is ListingModel
          ? args['listing'] as ListingModel
          : null;
      if (listing != null) {
        _editingListing = listing;
        _titleController.text = listing.title;
        _descriptionController.text = listing.description;
        _listingNegotiable = isNegotiablePriceUnit(listing.priceUnit);
        _priceController.text = listing.price <= 0
            ? ''
            : _formatPriceForEditField(listing.price);
        _quantityController.text = listing.quantity.toString();
        _sellerLineController.text = listing.sellerLine;
        _selectedCategory = listing.category.isEmpty ? null : listing.category;
        _selectedSubCategory = listing.subCategory.isEmpty
            ? null
            : listing.subCategory;
        _selectedPriceUnit = coercePriceUnitForCategory(
          _selectedCategory,
          _listingNegotiable ? null : listing.priceUnit,
        );
        final String qu = listing.quantityUnit.trim();
        if (qu.isEmpty) {
          _selectedQuantityUnit = listingQuantityUnits.first;
          _customQuantityUnitController.clear();
        } else if (listingQuantityUnits.contains(qu)) {
          _selectedQuantityUnit = qu;
          _customQuantityUnitController.clear();
        } else {
          _selectedQuantityUnit = listingQuantityUnitCustomChoice;
          _customQuantityUnitController.text = listing.quantityUnit;
        }
        _selectedProvince = listing.province.isEmpty ? null : listing.province;
        _selectedAmphoe = listing.amphoe.isEmpty ? null : listing.amphoe;
        _selectedRegion = regionForProvince(_selectedProvince);
        _autoDeductEnabled = listing.autoDeductEnabled;
        _existingImageUrls
          ..clear()
          ..addAll(listing.images);
      } else if (user != null) {
        _prefillSellerLineFromProfile(user);
      }
      // Listing detail's "Edit listing" passes only `listing`; load profile here
      // so `_user` is set and the screen does not stay on the loading indicator.
      user ??= await _authService.getCurrentUser();
      if (listing == null && user != null) {
        _prefillSellerLineFromProfile(user);
      }
      if (mounted) setState(() => _user = user);
      return;
    }
    final UserModel? u = await _authService.getCurrentUser();
    if (u != null) _prefillSellerLineFromProfile(u);
    if (mounted) setState(() => _user = u);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    _customQuantityUnitController.dispose();
    _sellerLineController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_pickedImages.length >= 3) return;
    try {
      final List<XFile> files = await _imagePicker.pickMultiImage(
        imageQuality: 82,
      );
      if (!mounted || files.isEmpty) return;
      final int remaining =
          3 - (_pickedImages.length + _existingImageUrls.length);
      if (remaining <= 0) {
        _showSnack(
          AppText.t(
            context,
            'เลือกได้สูงสุด 3 รูป',
            'Maximum 3 images allowed.',
          ),
        );
        return;
      }
      final List<Uint8List> toAdd = <Uint8List>[];
      for (final XFile x in files.take(remaining)) {
        final Uint8List raw = await x.readAsBytes();
        toAdd.add(await preprocessListingPhotoBytes(raw));
      }
      if (!mounted) return;
      setState(() => _pickedImages.addAll(toAdd));
      if (files.length > remaining && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(
                context,
                'เลือกได้สูงสุด 3 รูป — เพิ่ม ${toAdd.length} รูปจากทั้งหมด ${files.length} รูป',
                'Maximum 3 images allowed — added ${toAdd.length} of ${files.length} selected images.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _showSnack(
          AppText.t(
            context,
            'ไม่สามารถเปิดแกลเลอรีได้ กรุณาลองใหม่',
            'Unable to open gallery. Please try again.',
          ),
        );
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      if (index >= 0 && index < _pickedImages.length) {
        _pickedImages.removeAt(index);
      }
    });
  }

  void _removeExistingImage(int index) {
    setState(() {
      if (index >= 0 && index < _existingImageUrls.length) {
        _existingImageUrls.removeAt(index);
      }
    });
  }

  /// Quantity unit stored on the listing (never the dropdown sentinel).
  String _persistedQuantityUnitForProbe() {
    final String? sel = _selectedQuantityUnit;
    if (sel == null) return '';
    if (isListingQuantityUnitCustomChoice(sel)) {
      return _customQuantityUnitController.text.trim();
    }
    return sel;
  }

  Future<void> _submit() async {
    final String listingContentLocale = AppText.isThai(context) ? 'th' : 'en';
    final UserModel? user = _user;
    if (user == null) {
      _showSnack(
        AppText.t(
          context,
          'ไม่พบข้อมูลผู้ใช้งาน กรุณาเข้าสู่ระบบใหม่',
          'User not found. Please sign in again.',
        ),
      );
      return;
    }

    if (_selectedCategory == null) {
      _showSnack(
        AppText.t(context, 'กรุณาเลือกหมวดหมู่', 'Please select category.'),
      );
      return;
    }

    final List<String> subOptions = subCategoriesForCategory(_selectedCategory);
    if (subOptions.isNotEmpty && _selectedSubCategory == null) {
      _showSnack(
        AppText.t(context, 'กรุณาเลือกหมวดย่อย', 'Please select subcategory.'),
      );
      return;
    }

    if (_titleController.text.trim().isEmpty) {
      _showSnack(
        AppText.t(
          context,
          'กรุณากรอกชื่อประกาศตลาด',
          'Please enter a market listing title.',
        ),
      );
      return;
    }

    final double price = double.tryParse(_priceController.text.trim()) ?? 0.0;
    final double quantity =
        double.tryParse(_quantityController.text.trim()) ?? 0.0;
    if (quantity <= 0) {
      _showSnack(
        AppText.t(
          context,
          'กรุณากรอกจำนวนทั้งหมดที่มีให้ถูกต้อง',
          'Please enter a valid total quantity available.',
        ),
      );
      return;
    }
    if (price <= 0) {
      _showSnack(
        AppText.t(
          context,
          'กรุณากรอกรายการราคาให้ถูกต้อง',
          'Please enter a valid list price.',
        ),
      );
      return;
    }

    if (_selectedProvince == null) {
      _showSnack(
        AppText.t(context, 'กรุณาเลือกจังหวัด', 'Please select province.'),
      );
      return;
    }
    final List<String> amphoeOptions =
        thaiAmphoe[_selectedProvince!] ?? const <String>[];
    if (amphoeOptions.isNotEmpty && _selectedAmphoe == null) {
      _showSnack(
        AppText.t(context, 'กรุณาเลือกอำเภอ', 'Please select district.'),
      );
      return;
    }

    final String resolvedPriceUnit = _listingNegotiable
        ? negotiablePriceUnitThai
        : (_selectedPriceUnit ?? '');
    final String? quantityUnit = _selectedQuantityUnit;
    if (!_listingNegotiable &&
        (resolvedPriceUnit.isEmpty ||
            isNegotiablePriceUnit(resolvedPriceUnit))) {
      _showSnack(
        AppText.t(
          context,
          'กรุณาเลือกหน่วยราคา',
          'Please select a price unit.',
        ),
      );
      return;
    }
    if (quantityUnit == null) {
      _showSnack(
        AppText.t(
          context,
          'กรุณาเลือกหน่วยของจำนวนที่มี',
          'Please select quantity available (unit).',
        ),
      );
      return;
    }

    late final String resolvedQuantityUnit;
    if (isListingQuantityUnitCustomChoice(quantityUnit)) {
      resolvedQuantityUnit = _customQuantityUnitController.text.trim();
      if (resolvedQuantityUnit.isEmpty) {
        _showSnack(
          AppText.t(
            context,
            'กรุณาระบุหน่วยของจำนวน (เช่น ตร.ม. วิ่ง)',
            'Please enter a quantity unit (e.g. sq.m run, linear m).',
          ),
        );
        return;
      }
    } else {
      resolvedQuantityUnit = quantityUnit;
    }

    if (_autoDeductEnabled) {
      if (_listingNegotiable) {
        _showSnack(
          AppText.t(
            context,
            'ยังไม่รองรับหักสต็อกอัตโนมัติสำหรับประกาศแบบต่อรอง',
            'Auto-deduct is not supported for negotiable listings yet.',
          ),
        );
        return;
      }
      final ListingUnitKind pk = unitKindForPriceUnit(resolvedPriceUnit);
      final ListingUnitKind qk = unitKindForQuantityUnit(resolvedQuantityUnit);
      if (pk == ListingUnitKind.unknown ||
          qk == ListingUnitKind.unknown ||
          pk != qk ||
          pk == ListingUnitKind.lot) {
        _showSnack(
          AppText.t(
            context,
            'เพื่อเปิดหักสต็อกอัตโนมัติ หน่วยราคาและหน่วยจำนวนต้องอยู่ประเภทเดียวกัน (น้ำหนัก/จำนวน/พื้นที่) และต้องไม่ใช่ “ต่อล็อต”',
            'To enable auto-deduct, price unit and quantity unit must be the same kind (weight/count/area) and not “per lot”.',
          ),
        );
        return;
      }
    }

    final String listingId =
        _editingListing?.listingId ?? _listingService.allocateListingId();

    setState(() {
      _isSaving = true;
      _saveStatusMessage = AppText.t(
        context,
        'กำลังเตรียมข้อมูล...',
        'Preparing listing data...',
      );
    });
    try {
      final List<String> imageUrls = <String>[..._existingImageUrls];

      for (final Uint8List bytes in _pickedImages) {
        if (imageUrls.length >= 3) break;
        if (mounted) {
          setState(() {
            _saveStatusMessage = AppText.t(
              context,
              'กำลังอัปโหลดรูป...',
              'Uploading images...',
            );
          });
        }
        final String? url = await _storageService.uploadListingImageBytes(
          bytes,
          listingId,
        );
        if (url == null) {
          if (!mounted) return;
          final String detail =
              _storageService.lastUploadErrorDetail ?? 'Unknown upload error.';
          _showSnack(
            AppText.t(
              context,
              'อัปโหลดรูปไม่สำเร็จ: $detail',
              'Image upload failed: $detail',
            ),
          );
          return;
        }
        imageUrls.add(url);
      }

      final DateTime now = DateTime.now();
      if (mounted) {
        setState(() {
          _saveStatusMessage = AppText.t(
            context,
            'กำลังบันทึกประกาศ...',
            'Saving listing...',
          );
        });
      }
      final String trimmedTitle = _titleController.text.trim();
      final String trimmedDesc = _descriptionController.text.trim();
      final bool listingCopyChanged =
          _editingListing == null ||
          _editingListing!.title.trim() != trimmedTitle ||
          _editingListing!.description.trim() != trimmedDesc;

      // When editing, keep the original seller identity even if an admin is
      // performing the edit from their own account.
      final ListingModel? base = _editingListing;
      final String resolvedSellerId = base?.sellerId ?? user.uid;
      final String resolvedSellerName = base?.sellerName ?? user.displayName;
      final String resolvedSellerPhone = base?.sellerPhone ?? user.phone;
      final String resolvedSellerLine = base?.sellerLine ?? _sellerLineController.text.trim();

      final ListingModel listing = ListingModel(
        listingId: listingId,
        sellerId: resolvedSellerId,
        sellerName: resolvedSellerName,
        sellerPhone: resolvedSellerPhone,
        sellerLine: resolvedSellerLine,
        category: _selectedCategory!,
        subCategory: _selectedSubCategory ?? '',
        contentLocale: listingContentLocale,
        title: trimmedTitle,
        description: trimmedDesc,
        titleTranslated: listingCopyChanged
            ? ''
            : (_editingListing?.titleTranslated ?? ''),
        descriptionTranslated: listingCopyChanged
            ? ''
            : (_editingListing?.descriptionTranslated ?? ''),
        titleSourceLocale: listingCopyChanged
            ? ''
            : (_editingListing?.titleSourceLocale ?? ''),
        descriptionSourceLocale: listingCopyChanged
            ? ''
            : (_editingListing?.descriptionSourceLocale ?? ''),
        price: price,
        priceUnit: resolvedPriceUnit,
        quantity: quantity,
        quantityUnit: resolvedQuantityUnit,
        autoDeductEnabled: _autoDeductEnabled,
        images: imageUrls,
        province: _selectedProvince!,
        amphoe: _selectedAmphoe ?? '',
        region: regionForProvince(_selectedProvince!) ?? '',
        status: _editingListing?.status ?? 'active',
        isFeatured: _editingListing?.isFeatured ?? false,
        viewCount: _editingListing?.viewCount ?? 0,
        createdAt: _editingListing?.createdAt ?? now,
        expiresAt:
            _editingListing?.expiresAt ?? now.add(const Duration(days: 30)),
        soldAt: _editingListing?.soldAt,
      );

      final String? createdId = _editingListing == null
          ? await _listingService.createListing(listing).timeout(_uiSaveTimeout)
          : ((await _listingService
                        .updateListing(
                          listing,
                          clearMachineTranslations: listingCopyChanged,
                        )
                        .timeout(_uiSaveTimeout)) ==
                    true
                ? listing.listingId
                : null);

      if (!mounted) return;
      final bool recoveredAfterUiTimeout =
          createdId == null && await _verifySavedAfterUiTimeout(listing);
      // Re-check: _verifySavedAfterUiTimeout awaits a Firestore probe so the
      // widget may have been disposed in the meantime.
      if (!mounted) return;
      final String? finalListingId = recoveredAfterUiTimeout
          ? listing.listingId
          : createdId;
      if (finalListingId == null) {
        final String detail =
            _listingService.lastWriteErrorDetail ?? 'Unknown write error.';
        _showSnack(
          AppText.t(
            context,
            'ลงประกาศไม่สำเร็จ: $detail',
            'Failed to create listing: $detail',
          ),
        );
        return;
      }

      ListingTranslationService.requestSyncAfterSave(finalListingId);

      _showSnack(
        recoveredAfterUiTimeout
            ? AppText.t(
                context,
                'บันทึกสำเร็จ (หน้าจอหมดเวลา แต่ระบบยืนยันข้อมูลแล้ว)',
                'Saved successfully (UI timeout, write verified).',
              )
            : _listingService.lastWriteRecoveredFromTimeout
            ? AppText.t(
                context,
                'บันทึกสำเร็จ (เครือข่ายช้า ระบบยืนยันข้อมูลแล้ว)',
                'Saved successfully (slow network, write verified).',
              )
            : (_editingListing == null
                  ? AppText.t(
                      context,
                      'ลงประกาศสำเร็จ',
                      'Listing created successfully.',
                    )
                  : AppText.t(
                      context,
                      'บันทึกการแก้ไขแล้ว',
                      'Changes saved successfully.',
                    )),
      );
      Navigator.of(context).pop(true);
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _saveStatusMessage = AppText.t(
          context,
          'การบันทึกใช้เวลานาน กำลังตรวจสอบผลล่าสุด...',
          'Saving is taking longer. Verifying latest result...',
        );
      });
      final ListingModel probe = ListingModel(
        listingId: listingId,
        sellerId: _editingListing?.sellerId ?? (_user?.uid ?? ''),
        sellerName: _editingListing?.sellerName ?? (_user?.displayName ?? ''),
        sellerPhone: _editingListing?.sellerPhone ?? (_user?.phone ?? ''),
        sellerLine: _editingListing?.sellerLine ?? _sellerLineController.text.trim(),
        category: _selectedCategory ?? '',
        subCategory: _selectedSubCategory ?? '',
        contentLocale: listingContentLocale,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        price: double.tryParse(_priceController.text.trim()) ?? 0.0,
        priceUnit: _listingNegotiable
            ? negotiablePriceUnitThai
            : (_selectedPriceUnit ?? ''),
        quantity: double.tryParse(_quantityController.text.trim()) ?? 0.0,
        quantityUnit: _persistedQuantityUnitForProbe(),
        images: const <String>[],
        province: _selectedProvince ?? '',
        amphoe: _selectedAmphoe ?? '',
        region: regionForProvince(_selectedProvince) ?? '',
        status: _editingListing?.status ?? 'active',
        isFeatured: _editingListing?.isFeatured ?? false,
        viewCount: _editingListing?.viewCount ?? 0,
        createdAt: _editingListing?.createdAt ?? DateTime.now(),
        expiresAt:
            _editingListing?.expiresAt ??
            DateTime.now().add(const Duration(days: 30)),
        soldAt: _editingListing?.soldAt,
      );
      final bool recovered = await _verifySavedAfterUiTimeout(probe);
      if (!mounted) return;
      if (recovered) {
        ListingTranslationService.requestSyncAfterSave(listingId);
        _showSnack(
          AppText.t(
            context,
            'บันทึกสำเร็จ (เครือข่ายช้า ระบบยืนยันข้อมูลแล้ว)',
            'Saved successfully (slow network, write verified).',
          ),
        );
        Navigator.of(context).pop(true);
        return;
      }
      _showSnack(
        AppText.t(
          context,
          'บันทึกใช้เวลานานเกินกำหนด กรุณาลองใหม่',
          'Save timed out. Please try again.',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showSnack(
        AppText.t(
          context,
          'เกิดข้อผิดพลาดขณะบันทึกประกาศ: $error',
          'Unexpected error while saving listing: $error',
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveStatusMessage = null;
        });
      }
    }
  }

  Future<bool> _verifySavedAfterUiTimeout(ListingModel expected) async {
    for (int attempt = 0; attempt < 3; attempt++) {
      final ListingModel? latest = await _listingService.fetchListingById(
        expected.listingId,
        timeout: const Duration(seconds: 8),
      );
      if (_looksLikeSameListing(latest, expected)) {
        return true;
      }
      await Future<void>.delayed(Duration(seconds: attempt + 1));
    }
    return false;
  }

  bool _looksLikeSameListing(ListingModel? actual, ListingModel expected) {
    if (actual == null) return false;
    return actual.sellerId == expected.sellerId &&
        actual.title == expected.title &&
        actual.price == expected.price &&
        actual.quantity == expected.quantity &&
        actual.province == expected.province &&
        actual.amphoe == expected.amphoe &&
        actual.region == expected.region;
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatPriceForEditField(double price) {
    if (price == price.roundToDouble()) {
      return price.toInt().toString();
    }
    return price.toString();
  }

  @override
  Widget build(BuildContext context) {
    final UserModel? user = _user;
    final List<String> amphoeOptions = _selectedProvince != null
        ? (thaiAmphoe[_selectedProvince!] ?? const <String>[])
        : const <String>[];
    final List<String> subOptions = subCategoriesForCategory(_selectedCategory);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          _editingListing == null
              ? AppText.t(context, 'ลงประกาศ', 'Create Listing')
              : AppText.t(context, 'แก้ไขประกาศ', 'Edit Listing'),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: user == null
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint06,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        AppText.t(
                          context,
                          'กรอกข้อมูลให้ครบเพื่อให้ผู้ซื้อค้นหาและติดต่อคุณได้ง่ายขึ้น',
                          'Complete all details so buyers can find and contact you more easily.',
                        ),
                        style: AppTextStyles.sectionBody,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                AppText.t(
                                  context,
                                  'รูปสินค้า (สูงสุด 3 รูป)',
                                  'Product images (max 3)',
                                ),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed:
                                  (_isSaving ||
                                      (_pickedImages.length +
                                              _existingImageUrls.length) >=
                                          3)
                                  ? null
                                  : _pickImages,
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                              label: Text(
                                _pickedImages.isEmpty &&
                                        _existingImageUrls.isEmpty
                                    ? AppText.t(
                                        context,
                                        'เลือกรูปจากแกลเลอรี',
                                        'Choose images from gallery',
                                      )
                                    : AppText.t(
                                        context,
                                        'เพิ่มรูป (${_pickedImages.length + _existingImageUrls.length}/3)',
                                        'Add images (${_pickedImages.length + _existingImageUrls.length}/3)',
                                      ),
                              ),
                            ),
                            if (_existingImageUrls.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 88,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _existingImageUrls.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    return Stack(
                                      clipBehavior: Clip.none,
                                      children: <Widget>[
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: Image.network(
                                            _existingImageUrls[index],
                                            width: 88,
                                            height: 88,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          top: -4,
                                          right: -4,
                                          child: Material(
                                            color: Colors.black54,
                                            shape: const CircleBorder(),
                                            child: InkWell(
                                              customBorder:
                                                  const CircleBorder(),
                                              onTap: _isSaving
                                                  ? null
                                                  : () => _removeExistingImage(
                                                      index,
                                                    ),
                                              child: const Padding(
                                                padding: EdgeInsets.all(4),
                                                child: Icon(
                                                  Icons.close,
                                                  size: 18,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                            if (_pickedImages.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 88,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _pickedImages.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    return Stack(
                                      clipBehavior: Clip.none,
                                      children: <Widget>[
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: Image.memory(
                                            _pickedImages[index],
                                            width: 88,
                                            height: 88,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          top: -4,
                                          right: -4,
                                          child: Material(
                                            color: Colors.black54,
                                            shape: const CircleBorder(),
                                            child: InkWell(
                                              customBorder:
                                                  const CircleBorder(),
                                              onTap: _isSaving
                                                  ? null
                                                  : () => _removeImage(index),
                                              child: const Padding(
                                                padding: EdgeInsets.all(4),
                                                child: Icon(
                                                  Icons.close,
                                                  size: 18,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            AppDropdownField<String>(
                              value: _selectedCategory,
                              labelText: AppText.t(
                                context,
                                'หมวดหมู่ *',
                                'Category *',
                              ),
                              items: listingMainCategories
                                  .map(
                                    (String c) => DropdownMenuItem<String>(
                                      value: c,
                                      child: Text(categoryLabel(context, c)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (String? value) {
                                setState(() {
                                  _selectedCategory = value;
                                  _selectedSubCategory = null;
                                  _selectedPriceUnit =
                                      coercePriceUnitForCategory(value, null);
                                });
                              },
                            ),
                            if (_selectedCategory != null &&
                                subOptions.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 12),
                              AppDropdownField<String>(
                                value: _selectedSubCategory,
                                labelText: AppText.t(
                                  context,
                                  'หมวดย่อย *',
                                  'Subcategory *',
                                ),
                                items: subOptions
                                    .map(
                                      (String s) => DropdownMenuItem<String>(
                                        value: s,
                                        child: Text(
                                          subCategoryLabel(context, s),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (String? value) {
                                  setState(() {
                                    _selectedSubCategory = value;
                                  });
                                },
                              ),
                            ],
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _titleController,
                              labelText: AppText.t(
                                context,
                                'ชื่อประกาศตลาด *',
                                'Market listing title *',
                              ),
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _descriptionController,
                              labelText: AppText.t(
                                context,
                                'รายละเอียดสินค้าที่ขาย',
                                'Description on item to sell',
                              ),
                              maxLines: 5,
                            ),
                            const SizedBox(height: 12),
                            AppDropdownField<String>(
                              value: _listingNegotiable
                                  ? _pricingModeNegotiable
                                  : _pricingModeFixed,
                              labelText: AppText.t(
                                context,
                                'ราคาคงที่ / ต่อรองได้ *',
                                'Fixed / negotiable price *',
                              ),
                              selectedItemBuilder: (BuildContext ctx) {
                                return <Widget>[
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      AppText.t(
                                        ctx,
                                        'ราคาคงที่',
                                        'Fixed Price',
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      AppText.t(
                                        ctx,
                                        'ราคาต่อรองได้',
                                        'Negotiable Price',
                                      ),
                                    ),
                                  ),
                                ];
                              },
                              items: <DropdownMenuItem<String>>[
                                DropdownMenuItem<String>(
                                  value: _pricingModeFixed,
                                  child: Text(
                                    AppText.t(
                                      context,
                                      'ราคาคงที่',
                                      'Fixed Price',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem<String>(
                                  value: _pricingModeNegotiable,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Text(
                                          AppText.t(
                                            context,
                                            'ราคาต่อรองได้',
                                            'Negotiable Price',
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          AppText.t(
                                            context,
                                            '(จำกัดส่วนลดได้ไม่เกิน 20% จากราคาที่ระบุ)',
                                            '(Limited to 20% discount on listed price.)',
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            height: 1.25,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (String? value) {
                                if (value == null) return;
                                setState(() {
                                  _listingNegotiable =
                                      value == _pricingModeNegotiable;
                                  if (_listingNegotiable) {
                                    _autoDeductEnabled = false;
                                  }
                                  if (!_listingNegotiable) {
                                    _selectedPriceUnit =
                                        coercePriceUnitForCategory(
                                          _selectedCategory,
                                          _selectedPriceUnit,
                                        );
                                  }
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            if (!_listingNegotiable)
                              AppDropdownField<String>(
                                value: _selectedPriceUnit,
                                labelText: AppText.t(
                                  context,
                                  'หน่วยราคา (บาท) *',
                                  'Price unit (THB) *',
                                ),
                                items: priceUnitsForCategory(_selectedCategory)
                                    .map(
                                      (String u) => DropdownMenuItem<String>(
                                        value: u,
                                        child: Text(priceUnitLabel(context, u)),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (String? value) {
                                  setState(() => _selectedPriceUnit = value);
                                },
                              ),
                            if (!_listingNegotiable) const SizedBox(height: 12),
                            AppTextField(
                              controller: _priceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              labelText: AppText.t(
                                context,
                                'รายการราคา (บาท) *',
                                'List price (THB) *',
                              ),
                            ),
                            const SizedBox(height: 12),
                            AppDropdownField<String>(
                              value: _selectedQuantityUnit,
                              labelText: AppText.t(
                                context,
                                'หน่วยของจำนวนที่มี *',
                                'Quantity available (unit) *',
                              ),
                              items: listingQuantityUnitDropdownValues()
                                  .map(
                                    (String u) => DropdownMenuItem<String>(
                                      value: u,
                                      child: Text(
                                        quantityUnitLabel(context, u),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (String? value) {
                                setState(() {
                                  _selectedQuantityUnit = value;
                                  if (!isListingQuantityUnitCustomChoice(
                                    value,
                                  )) {
                                    _customQuantityUnitController.clear();
                                  }
                                });
                              },
                            ),
                            if (isListingQuantityUnitCustomChoice(
                              _selectedQuantityUnit,
                            )) ...<Widget>[
                              const SizedBox(height: 12),
                              AppTextField(
                                controller: _customQuantityUnitController,
                                labelText: AppText.t(
                                  context,
                                  'ระบุหน่วยเอง (เช่น ตร.ม. วิ่ง, ต่อเมตร)',
                                  'Custom unit (e.g. sq.m run, per metre)',
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _quantityController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              labelText: AppText.t(
                                context,
                                'จำนวนทั้งหมดที่มี *',
                                'Total quantity available *',
                              ),
                            ),
                            const SizedBox(height: 12),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: _autoDeductEnabled,
                              onChanged: _listingNegotiable
                                  ? null
                                  : (bool v) => setState(() {
                                      _autoDeductEnabled = v;
                                    }),
                              title: Text(
                                AppText.t(
                                  context,
                                  'เปิดหักสต็อกอัตโนมัติ (เตรียมรองรับในอนาคต)',
                                  'Enable auto-deduct stock (future feature)',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                AppText.t(
                                  context,
                                  'เมื่อเปิดใช้งาน หน่วยราคาและหน่วยจำนวนต้องอยู่ประเภทเดียวกัน (น้ำหนัก/จำนวน/พื้นที่)',
                                  'When enabled, price and quantity units must be the same kind (weight/count/area).',
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            RegionProvinceDistrictSelector(
                              showRegionSelector: false,
                              selectedRegion: _selectedRegion,
                              selectedProvince: _selectedProvince,
                              selectedAmphoe: _selectedAmphoe,
                              requiredMark: '*',
                              regionLabelText: AppText.t(
                                context,
                                'ภูมิภาค',
                                'Region',
                              ),
                              provinceLabelText: AppText.t(
                                context,
                                'จังหวัด',
                                'Province',
                              ),
                              districtLabelText: amphoeOptions.isEmpty
                                  ? AppText.t(
                                      context,
                                      'อำเภอ (ยังไม่รองรับจังหวัดนี้)',
                                      'District (not available for this province)',
                                    )
                                  : AppText.t(context, 'อำเภอ', 'District'),
                              allRegionsLabelText: AppText.t(
                                context,
                                'ทุกภูมิภาค',
                                'All regions',
                              ),
                              allProvincesLabelText: AppText.t(
                                context,
                                'ทุกจังหวัด',
                                'All provinces',
                              ),
                              onRegionChanged: (String? value) {
                                setState(() {
                                  _selectedRegion = value;
                                  _selectedProvince = null;
                                  _selectedAmphoe = null;
                                });
                              },
                              onProvinceChanged: (String? value) {
                                setState(() {
                                  _selectedProvince = value;
                                  _selectedAmphoe = null;
                                  _selectedRegion = regionForProvince(value);
                                });
                              },
                              onAmphoeChanged: (String? value) {
                                setState(() {
                                  _selectedAmphoe = value;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: _sellerLineController,
                              labelText: AppText.t(
                                context,
                                'LINE ID (เติมจากโปรไฟล์ได้ — แก้ไขได้)',
                                'LINE ID (prefilled from profile when set)',
                              ),
                            ),
                            const SizedBox(height: 22),
                            if (_isSaving &&
                                _saveStatusMessage != null) ...<Widget>[
                              Text(
                                _saveStatusMessage!,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.listingCaption,
                              ),
                              const SizedBox(height: 8),
                            ],
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primaryGreen,
                                foregroundColor: AppColors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              onPressed: _isSaving ? null : _submit,
                              child: _isSaving
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.white,
                                      ),
                                    )
                                  : Text(
                                      AppText.t(
                                        context,
                                        _editingListing == null
                                            ? 'ลงประกาศ'
                                            : 'บันทึกการแก้ไข',
                                        _editingListing == null
                                            ? 'Create Listing'
                                            : 'Save Changes',
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
