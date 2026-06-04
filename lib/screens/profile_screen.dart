import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/app_colors.dart';
import '../constants/feature_flags.dart';
import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/user_model.dart';
import '../services/admin_claim_service.dart';
import '../services/auth_service.dart';
import '../screens/admin_user_moderation_screen.dart';
import '../services/listing_service.dart';
import '../services/pending_deep_link.dart';
import '../services/storage_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/app_form_widgets.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/localized_location_widgets.dart';
import '../utils/image_upload_preprocess.dart';
import 'admin_support_inbox_screen.dart';
import 'conversations_inbox_screen.dart';
import 'login_screen.dart';
import 'my_market_screen.dart';
import 'support_tickets_screen.dart';
import 'third_party_notices_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final ListingService _listingService = ListingService();
  final StorageService _storageService = StorageService();
  final ImagePicker _imagePicker = ImagePicker();

  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _lineIdController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  UserModel? _existingProfile;
  Uint8List? _pickedProfileImage;
  final Set<String> _selectedFarmCategories = <String>{};
  String? _selectedProvince;
  String? _selectedAmphoe;
  bool _isSupportAdmin = false;

  /// When false, profile fields are read-only until the user taps Edit profile.
  bool _isEditing = false;

  List<String> _orderedSelectedFarmCategories() {
    return listingMainCategories
        .where(_selectedFarmCategories.contains)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _phoneController.dispose();
    _lineIdController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await _authService.getCurrentUser();
    final User? authUser = FirebaseAuth.instance.currentUser;
    bool isAdmin = false;
    if (authUser != null) {
      isAdmin = await AdminClaimService().userIsSupportAdmin();
    }
    if (!mounted) return;
    _existingProfile = profile;
    _isSupportAdmin = isAdmin;
    _displayNameController.text = profile?.displayName ?? '';
    _phoneController.text =
        FirebaseAuth.instance.currentUser?.phoneNumber ?? profile?.phone ?? '';
    _lineIdController.text = profile?.lineId ?? '';
    _selectedFarmCategories
      ..clear()
      ..addAll(profile?.farmInterestCategories ?? const <String>[]);
    _selectedProvince = profile?.province.isNotEmpty == true
        ? profile!.province
        : null;
    _selectedAmphoe = profile?.amphoe.isNotEmpty == true
        ? profile!.amphoe
        : null;
    _pickedProfileImage = null;
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isEditing = profile == null;
    });
  }

  ImageProvider<Object>? _profileImageProvider() {
    if (_pickedProfileImage != null) {
      return MemoryImage(_pickedProfileImage!);
    }
    final String imageUrl = _existingProfile?.profileImage ?? '';
    if (imageUrl.isNotEmpty) {
      return NetworkImage(imageUrl);
    }
    return null;
  }

  Future<void> _pickProfileImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;
      final Uint8List raw = await image.readAsBytes();
      final Uint8List? processed = await preprocessProfileAvatarBytes(raw);
      if (!mounted) return;
      setState(() => _pickedProfileImage = processed ?? raw);
    } catch (_) {
      _showSnack(
        AppText.t(
          context,
          'ไม่สามารถเลือกรูปได้ กรุณาลองใหม่',
          'Unable to pick image. Please try again.',
        ),
      );
    }
  }

  Future<void> _saveProfile() async {
    final current = FirebaseAuth.instance.currentUser;
    if (current == null) {
      _showSnack(
        AppText.t(context, 'กรุณาเข้าสู่ระบบใหม่', 'Please sign in again.'),
      );
      return;
    }
    if (_displayNameController.text.trim().isEmpty) {
      _showSnack(
        AppText.t(context, 'กรุณากรอกชื่อ-นามสกุล', 'Please enter full name.'),
      );
      return;
    }
    if (_selectedFarmCategories.isEmpty) {
      _showSnack(
        AppText.t(
          context,
          'กรุณาเลือกประเภทฟาร์มอย่างน้อย 1 หมวด',
          'Please select at least one farm type category.',
        ),
      );
      return;
    }
    if (_selectedProvince == null || _selectedProvince!.isEmpty) {
      _showSnack(
        AppText.t(context, 'กรุณาเลือกจังหวัด', 'Please select province.'),
      );
      return;
    }
    final amphoeOptions = thaiAmphoe[_selectedProvince!] ?? const <String>[];
    if (amphoeOptions.isNotEmpty &&
        (_selectedAmphoe == null || _selectedAmphoe!.isEmpty)) {
      _showSnack(
        AppText.t(context, 'กรุณาเลือกอำเภอ', 'Please select district.'),
      );
      return;
    }

    final bool wasNewProfile = _existingProfile == null;
    setState(() => _isSaving = true);
    try {
      String profileImageUrl = _existingProfile?.profileImage ?? '';
      if (_pickedProfileImage != null) {
        final uploaded = await _storageService.uploadProfileImageBytes(
          _pickedProfileImage!,
          current.uid,
        );
        if (uploaded == null) {
          if (!mounted) return;
          final String detail =
              _storageService.lastUploadErrorDetail ?? 'Unknown upload error.';
          _showSnack(
            AppText.t(
              context,
              'อัปโหลดรูปโปรไฟล์ไม่สำเร็จ: $detail',
              'Could not upload profile photo: $detail',
            ),
          );
          return;
        }
        profileImageUrl = uploaded;
      }

      final profile = UserModel(
        uid: current.uid,
        displayName: _displayNameController.text.trim(),
        phone: current.phoneNumber ?? _existingProfile?.phone ?? '',
        lineId: _lineIdController.text.trim(),
        province: _selectedProvince!,
        amphoe: _selectedAmphoe ?? '',
        farmInterestCategories: _orderedSelectedFarmCategories(),
        profileImage: profileImageUrl,
        createdAt: _existingProfile?.createdAt ?? DateTime.now(),
        isActive: _existingProfile?.isActive ?? true,
      );

      final ok = _existingProfile == null
          ? await _authService.createUserProfile(profile)
          : await _authService.updateUserProfile(profile);
      if (!mounted) return;
      if (ok != true) {
        _showSnack(
          AppText.t(
            context,
            'บันทึกโปรไฟล์ไม่สำเร็จ กรุณาลองใหม่',
            'Failed to save profile. Please try again.',
          ),
        );
        return;
      }

      // Update UI immediately so we are not blocked if Firestore read hangs.
      setState(() {
        _existingProfile = profile;
        _pickedProfileImage = null;
        _isEditing = false;
      });
      try {
        await _loadProfile().timeout(const Duration(seconds: 15));
      } catch (_) {
        // Local state already reflects the save; refresh is best-effort.
      }
      if (!mounted) return;
      _showSnack(AppText.t(context, 'บันทึกข้อมูลแล้ว', 'Profile saved.'));
      if (wasNewProfile) {
        PendingDeepLink.openListingIfPendingAfterFrame();
      }
    } catch (error) {
      if (mounted) {
        _showSnack(
          AppText.t(
            context,
            'บันทึกโปรไฟล์ผิดพลาด: $error',
            'Profile save error: $error',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final bool? shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(AppText.t(context, 'ออกจากระบบ', 'Sign Out')),
          content: Text(
            AppText.t(
              context,
              'ต้องการออกจากระบบใช่หรือไม่?',
              'Do you want to sign out?',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppText.t(context, 'ยกเลิก', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
              ),
              child: Text(AppText.t(context, 'ออกจากระบบ', 'Sign Out')),
            ),
          ],
        );
      },
    );
    if (shouldSignOut != true) return;
    await _authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _beginEditing() {
    setState(() => _isEditing = true);
  }

  Future<void> _cancelEditing() async {
    if (_existingProfile == null) return;
    await _loadProfile();
  }

  Widget _profileLabeledValue(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTextStyles.profileLabel),
          const SizedBox(height: 4),
          Text(value.isEmpty ? '—' : value, style: AppTextStyles.profileValue),
        ],
      ),
    );
  }

  Widget _buildProfileAvatar() {
    final Widget avatar = CircleAvatar(
      radius: 44,
      backgroundColor: AppColors.primaryTint12,
      backgroundImage: _profileImageProvider(),
      child:
          (_pickedProfileImage == null &&
              (_existingProfile?.profileImage.isEmpty ?? true))
          ? const Icon(Icons.person, size: 42, color: AppColors.primaryGreen)
          : null,
    );
    if (!_isEditing) {
      return Center(child: avatar);
    }
    return Center(
      child: GestureDetector(
        onTap: _pickProfileImage,
        child: Stack(
          children: <Widget>[
            avatar,
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: AppColors.primaryGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.edit, color: AppColors.white, size: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final amphoeOptions = _selectedProvince != null
        ? (thaiAmphoe[_selectedProvince!] ?? const <String>[])
        : const <String>[];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(AppText.t(context, 'โปรไฟล์', 'Profile')),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : firebaseUser == null
            ? Center(
                child: Text(
                  AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildProfileAvatar(),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint06,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          StreamBuilder<List<ListingModel>>(
                            stream: _listingService.getMyListings(
                              firebaseUser.uid,
                            ),
                            builder: (context, snapshot) {
                              final count = snapshot.data?.length ?? 0;
                              return Text(
                                AppText.t(
                                  context,
                                  'จำนวนประกาศทั้งหมด: $count รายการ',
                                  'Total listings: $count',
                                ),
                                style: AppTextStyles.sectionBody,
                                textAlign: TextAlign.center,
                              );
                            },
                          ),
                          if (AppFeatureFlags.ratingsEnabled) ...<Widget>[
                            const SizedBox(height: 12),
                            Text(
                              AppText.t(
                                context,
                                'คะแนนผู้ขายของคุณ',
                                'Your seller rating',
                              ),
                              style: AppTextStyles.profileLabel,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            StreamBuilder<
                              DocumentSnapshot<Map<String, dynamic>>
                            >(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(firebaseUser.uid)
                                  .snapshots(),
                              builder: (context, sellerSnap) {
                                final Map<String, dynamic>? data = sellerSnap
                                    .data
                                    ?.data();
                                final double rating =
                                    (data?['rating'] as num?)?.toDouble() ?? 0;
                                final int ratingCount =
                                    (data?['ratingCount'] as num?)?.toInt() ??
                                    0;
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 18,
                                      color: Colors.amber,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        ratingCount > 0
                                            ? '${rating.toStringAsFixed(1)} (${AppText.t(context, '$ratingCount รีวิว', '$ratingCount reviews')})'
                                            : '${rating.toStringAsFixed(1)} (${AppText.t(context, 'ยังไม่มีรีวิว', 'No reviews yet')})',
                                        style: AppTextStyles.sectionBody,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: <Widget>[
                          ListTile(
                            leading: const Icon(
                              Icons.storefront_outlined,
                              color: AppColors.primaryGreen,
                            ),
                            title: Text(
                              AppText.t(context, 'ตลาดของฉัน', 'My Market'),
                            ),
                            subtitle: Text(
                              AppText.t(
                                context,
                                'ดูรายการที่ขาย/ซื้อ และข้อเสนอทั้งหมดในที่เดียว',
                                'Manage your listings and offers in one place.',
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const MyMarketScreen(),
                                ),
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(
                              Icons.chat_bubble_outline,
                              color: AppColors.primaryGreen,
                            ),
                            title: Text(AppText.t(context, 'แชท', 'Chats')),
                            subtitle: Text(
                              AppText.t(
                                context,
                                'ข้อความกับผู้ซื้อและผู้ขาย',
                                'Messages with buyers and sellers.',
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const ConversationsInboxScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_isEditing) ...<Widget>[
                      AppTextField(
                        controller: _displayNameController,
                        labelText: AppText.t(
                          context,
                          'ชื่อ-นามสกุล',
                          'Full name',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        readOnly: true,
                        controller: _phoneController,
                        decoration: InputDecoration(
                          labelText: AppText.t(
                            context,
                            'เบอร์โทรศัพท์',
                            'Phone number',
                          ),
                          border: AppFormWidgets.defaultInputBorder,
                        ),
                      ),
                      const SizedBox(height: 12),
                      InputDecorator(
                        decoration: InputDecoration(
                          labelText: AppText.t(
                            context,
                            'ประเภทฟาร์ม (เลือกได้หลายหมวด)',
                            'Farm type (select all that apply)',
                          ),
                          alignLabelWithHint: true,
                          border: AppFormWidgets.defaultInputBorder,
                        ),
                        child: Column(
                          children: <Widget>[
                            for (final String category in listingMainCategories)
                              CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: _selectedFarmCategories.contains(
                                  category,
                                ),
                                onChanged: (bool? checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _selectedFarmCategories.add(category);
                                    } else {
                                      _selectedFarmCategories.remove(category);
                                    }
                                  });
                                },
                                title: Text(
                                  categoryLabel(context, category),
                                  style: AppTextStyles.sectionBody,
                                ),
                                activeColor: AppColors.primaryGreen,
                                checkColor: AppColors.white,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      RegionProvinceDistrictSelector(
                        showRegionSelector: false,
                        selectedRegion: null,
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
                        onRegionChanged: (_) {},
                        onProvinceChanged: (String? value) {
                          setState(() {
                            _selectedProvince = value;
                            _selectedAmphoe = null;
                          });
                        },
                        onAmphoeChanged: (String? value) {
                          setState(() => _selectedAmphoe = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: _lineIdController,
                        labelText: AppText.t(
                          context,
                          'LINE ID (ไม่บังคับ)',
                          'LINE ID (optional)',
                        ),
                      ),
                    ] else ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              AppText.t(
                                context,
                                'รหัสผู้ใช้ (UID)',
                                'User ID (UID)',
                              ),
                              style: AppTextStyles.profileLabel.copyWith(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: SelectableText(
                                      firebaseUser.uid,
                                      style: AppTextStyles.profileValue
                                          .copyWith(
                                            fontSize: 10.5,
                                            fontFamily: 'monospace',
                                            height: 1.2,
                                            color: Colors.grey.shade600,
                                          ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: AppText.t(context, 'คัดลอก', 'Copy'),
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: firebaseUser.uid),
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          AppText.t(
                                            context,
                                            'คัดลอก UID แล้ว',
                                            'UID copied.',
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.copy_outlined,
                                    size: 18,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _profileLabeledValue(
                        AppText.t(context, 'ชื่อ-นามสกุล', 'Full name'),
                        _displayNameController.text.trim(),
                      ),
                      _profileLabeledValue(
                        AppText.t(context, 'เบอร์โทรศัพท์', 'Phone number'),
                        _phoneController.text.trim(),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              AppText.t(context, 'ประเภทฟาร์ม', 'Farm type'),
                              style: AppTextStyles.profileLabel,
                            ),
                            const SizedBox(height: 8),
                            if (_orderedSelectedFarmCategories().isEmpty)
                              Text('—', style: AppTextStyles.profileValue)
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  for (final String category
                                      in _orderedSelectedFarmCategories())
                                    Chip(
                                      label: Text(
                                        categoryLabel(context, category),
                                        style: AppTextStyles.sectionBody
                                            .copyWith(fontSize: 13),
                                      ),
                                      backgroundColor: AppColors.primaryTint08,
                                      side: BorderSide.none,
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      _profileLabeledValue(
                        AppText.t(context, 'จังหวัด', 'Province'),
                        provinceLabel(context, _selectedProvince ?? ''),
                      ),
                      _profileLabeledValue(
                        amphoeOptions.isEmpty
                            ? AppText.t(
                                context,
                                'อำเภอ (ยังไม่รองรับจังหวัดนี้)',
                                'District (not available for this province)',
                              )
                            : AppText.t(context, 'อำเภอ', 'District'),
                        amphoeLabel(
                          context,
                          _selectedAmphoe ?? '',
                          province: _selectedProvince,
                        ),
                      ),
                      _profileLabeledValue(
                        AppText.t(
                          context,
                          'LINE ID (ไม่บังคับ)',
                          'LINE ID (optional)',
                        ),
                        _lineIdController.text.trim(),
                      ),
                      OutlinedButton(
                        onPressed: _beginEditing,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryGreen,
                          side: const BorderSide(color: AppColors.primaryGreen),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          AppText.t(context, 'แก้ไขโปรไฟล์', 'Edit profile'),
                        ),
                      ),
                    ],
                    if (_isEditing) ...<Widget>[
                      const SizedBox(height: 18),
                      if (_existingProfile != null)
                        OutlinedButton(
                          onPressed: _isSaving ? null : _cancelEditing,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryGreen,
                            side: const BorderSide(
                              color: AppColors.primaryGreen,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(AppText.t(context, 'ยกเลิก', 'Cancel')),
                        ),
                      if (_existingProfile != null) const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _isSaving ? null : _saveProfile,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : Text(
                                AppText.t(
                                  context,
                                  'บันทึกโปรไฟล์',
                                  'Save profile',
                                ),
                              ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _confirmSignOut,
                      icon: const Icon(Icons.logout),
                      label: Text(AppText.t(context, 'ออกจากระบบ', 'Sign Out')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryGreen,
                        side: const BorderSide(color: AppColors.primaryGreen),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: <Widget>[
                          ListTile(
                            leading: const Icon(
                              Icons.help_outline,
                              color: AppColors.primaryGreen,
                            ),
                            title: Text(
                              AppText.t(
                                context,
                                'ช่วยเหลือและสนับสนุน',
                                'Help & support',
                              ),
                            ),
                            subtitle: Text(
                              AppText.t(
                                context,
                                'ขอบคุณที่ติดต่อเรา ทีมงานจะตอบกลับโดยเร็วที่สุด',
                                'Thanks for reaching out — we’ll get back to you soon.',
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SupportTicketsScreen(),
                                ),
                              );
                            },
                          ),
                          if (_isSupportAdmin)
                            ListTile(
                              leading: const Icon(
                                Icons.admin_panel_settings_outlined,
                                color: AppColors.primaryGreen,
                              ),
                              title: Text(
                                AppText.t(
                                  context,
                                  'แอดมิน: กล่องข้อความสนับสนุน',
                                  'Admin: support inbox',
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const AdminSupportInboxScreen(),
                                  ),
                                );
                              },
                            ),
                          if (_isSupportAdmin)
                            ListTile(
                              leading: const Icon(
                                Icons.gavel_outlined,
                                color: AppColors.primaryGreen,
                              ),
                              title: Text(
                                AppText.t(
                                  context,
                                  'แอดมิน: บล็อก/ปลดบล็อกผู้ใช้',
                                  'Admin: block/unblock users',
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const AdminUserModerationScreen(),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ThirdPartyNoticesScreen(),
                          ),
                        );
                      },
                      child: Text(
                        AppText.t(
                          context,
                          'ข้อมูลแหล่งที่มาและข้อกำหนด',
                          'Third-party notices',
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
