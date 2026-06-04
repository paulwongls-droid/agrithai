import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/feature_flags.dart';
import '../l10n/app_text.dart';
import '../models/transaction_model.dart';
import '../models/transaction_review_model.dart';
import '../services/transaction_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';

class TransactionDetailScreen extends StatefulWidget {
  const TransactionDetailScreen({super.key, required this.transactionId});

  final String transactionId;

  @override
  State<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  final TransactionService _transactionService = TransactionService();
  final TextEditingController _reviewText = TextEditingController();
  double _score = 5;
  bool _saving = false;

  Widget _starRating({
    required double value,
    required bool enabled,
    required void Function(double v) onChanged,
    double size = 28,
  }) {
    final int selected = value.round().clamp(1, 5);
    return Row(
      children: List<Widget>.generate(5, (i) {
        final int star = i + 1;
        final bool on = star <= selected;
        return IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          onPressed: enabled ? () => onChanged(star.toDouble()) : null,
          icon: Icon(
            on ? Icons.star_rounded : Icons.star_outline_rounded,
            color: Colors.amber,
            size: size,
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    _reviewText.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _markCompleted(TransactionModel tx) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _transactionService.markCompleted(tx.transactionId);
      if (!mounted) return;
      _snack(AppText.t(context, 'ทำรายการสำเร็จแล้ว', 'Marked as completed.'));
    } catch (_) {
      if (!mounted) return;
      _snack(AppText.t(context, 'ทำรายการไม่สำเร็จ', 'Action failed.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _submitReview(TransactionModel tx, String uid) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final SubmitReviewResult result = await _transactionService.submitReview(
        tx: tx,
        authorId: uid,
        score: _score,
        text: _reviewText.text,
      );
      if (!mounted) return;
      switch (result) {
        case SubmitReviewResult.success:
          _reviewText.clear();
          _snack(
            AppText.t(
              context,
              'บันทึกรีวิวแล้ว — อัปเดตคะแนนบนโปรไฟล์ของอีกฝ่ายแล้ว',
              'Review saved — their profile rating has been updated.',
            ),
          );
        case SubmitReviewResult.ratingAggregationFailed:
          _reviewText.clear();
          _snack(
            AppText.t(
              context,
              'บันทึกรีวิวแล้ว แต่ยังอัปเดตคะแนนเฉลี่ยบนโปรไฟล์ไม่สำเร็จ — ตรวจสัญญาณ หรือให้แอดมิน deploy Firebase Functions (syncTransactionReviewRating) แล้วเปิดหน้านี้อีกครั้ง',
              'Review saved, but their star average could not be updated. Check your connection, or ask your admin to deploy Firebase Functions (syncTransactionReviewRating), then open this screen again.',
            ),
          );
        case SubmitReviewResult.transactionNotCompleted:
          _snack(
            AppText.t(
              context,
              'ให้คะแนนไม่ได้ — รายการต้องเสร็จสิ้นก่อน',
              'Cannot rate yet — the transaction must be completed first.',
            ),
          );
        case SubmitReviewResult.alreadyReviewed:
          _snack(
            AppText.t(
              context,
              'คุณให้คะแนนในรายการนี้ไปแล้ว',
              'You already submitted a review for this transaction.',
            ),
          );
        case SubmitReviewResult.notParticipant:
          _snack(
            AppText.t(
              context,
              'ให้คะแนนไม่สำเร็จ — บัญชีนี้ไม่ใช่ผู้ซื้อหรือผู้ขายในรายการ',
              'Could not submit — this account is not the buyer or seller on this deal.',
            ),
          );
        case SubmitReviewResult.noCounterpartyToRate:
          _snack(
            AppText.t(
              context,
              'ให้คะแนนไม่ได้ — ไม่มีคู่ค้าในระบบให้ให้คะแนน (เช่น ขายนอกแอป)',
              'Cannot rate — there is no in-app counterparty for this sale.',
            ),
          );
        case SubmitReviewResult.reviewSaveFailed:
          _snack(
            AppText.t(
              context,
              'บันทึกรีวิวไม่สำเร็จ — ตรวจสัญญาณแล้วลองใหม่',
              'Could not save your review — check your connection and try again.',
            ),
          );
        case SubmitReviewResult.emptyAuthor:
        case SubmitReviewResult.invalidScore:
          _snack(
            AppText.t(
              context,
              'ส่งไม่สำเร็จ — กรุณาเข้าสู่ระบบใหม่หรือเลือกคะแนนใหม่',
              'Could not submit — sign in again or pick a star rating.',
            ),
          );
      }
    } catch (_) {
      if (!mounted) return;
      _snack(
        AppText.t(
          context,
          'ให้คะแนนไม่สำเร็จ — เกิดข้อผิดพลาดที่ไม่คาดคิด',
          'Could not submit — an unexpected error occurred.',
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'การซื้อขาย', 'Transaction'),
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
            ? Center(
                child: Text(
                  AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'),
                ),
              )
            : StreamBuilder<TransactionModel?>(
                stream: _transactionService.watchTransaction(
                  widget.transactionId,
                ),
                builder: (context, snap) {
                  final TransactionModel? tx = snap.data;
                  if (snap.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          AppText.t(
                            context,
                            'โหลดไม่สำเร็จหรือไม่มีสิทธิ์',
                            'Could not load or access denied.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  if (snap.connectionState == ConnectionState.waiting &&
                      tx == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (tx == null) {
                    return Center(
                      child: Text(
                        AppText.t(
                          context,
                          'ไม่พบรายการ',
                          'Transaction not found.',
                        ),
                      ),
                    );
                  }

                  final bool canComplete = tx.status != 'completed';

                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primaryTint06,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                AppText.t(context, 'สถานะ', 'Status'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(tx.status),
                              const SizedBox(height: 8),
                              Text(
                                AppText.t(
                                  context,
                                  'ราคาที่ตกลง: ฿${tx.agreedAmount.toStringAsFixed(0)}',
                                  'Agreed: ฿${tx.agreedAmount.toStringAsFixed(0)}',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (canComplete)
                          FilledButton(
                            onPressed: _saving
                                ? null
                                : () => _markCompleted(tx),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryGreen,
                              foregroundColor: AppColors.white,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child: Text(
                              AppText.t(
                                context,
                                'ทำรายการสำเร็จ',
                                'Mark completed',
                              ),
                            ),
                          ),
                        if (!canComplete &&
                            AppFeatureFlags.ratingsEnabled) ...<Widget>[
                          Text(
                            AppText.t(
                              context,
                              'ทำรายการเสร็จสิ้นแล้ว คุณสามารถให้คะแนนกันได้',
                              'Completed. You can rate each other.',
                            ),
                          ),
                          const SizedBox(height: 10),
                          StreamBuilder<List<TransactionReviewModel>>(
                            stream: _transactionService.watchReviews(
                              transactionId: tx.transactionId,
                            ),
                            builder: (context, reviewSnap) {
                              final List<TransactionReviewModel> reviews =
                                  reviewSnap.data ??
                                  const <TransactionReviewModel>[];
                              final bool already = reviews.any(
                                (r) => r.reviewId == user.uid,
                              );
                              if (already) {
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    AppText.t(
                                      context,
                                      'คุณให้คะแนนแล้ว',
                                      'You already reviewed.',
                                    ),
                                  ),
                                );
                              }
                              final bool iAmBuyer = user.uid == tx.buyerId;
                              final bool iAmSeller = user.uid == tx.sellerId;
                              final String reviewingTh = iAmBuyer
                                  ? 'คุณกำลังให้คะแนน “ผู้ขาย”'
                                  : (iAmSeller
                                        ? 'คุณกำลังให้คะแนน “ผู้ซื้อ”'
                                        : 'คุณกำลังให้คะแนนคู่ค้า');
                              final String reviewingEn = iAmBuyer
                                  ? 'You are reviewing the seller.'
                                  : (iAmSeller
                                        ? 'You are reviewing the buyer.'
                                        : 'You are reviewing the counterparty.');
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      AppText.t(
                                        context,
                                        'ให้คะแนน',
                                        'Leave a rating',
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      AppText.t(
                                        context,
                                        reviewingTh,
                                        reviewingEn,
                                      ),
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 12,
                                        height: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    _starRating(
                                      value: _score,
                                      enabled: !_saving,
                                      onChanged: (v) =>
                                          setState(() => _score = v),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _reviewText,
                                      maxLines: 3,
                                      decoration: InputDecoration(
                                        hintText: AppText.t(
                                          context,
                                          'ตัวอย่าง: ตอบไว ซื้อขายราบรื่น คุยง่าย ตกลงกันได้ดี แนะนำครับ/ค่ะ',
                                          'Example: Responded quickly, the deal was smooth, and communication was easy. Would trade again.',
                                        ),
                                        hintStyle: TextStyle(
                                          color: Colors.grey.shade400,
                                          fontStyle: FontStyle.italic,
                                          height: 1.25,
                                        ),
                                        border: const OutlineInputBorder(),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    FilledButton(
                                      onPressed: _saving
                                          ? null
                                          : () => _submitReview(tx, user.uid),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primaryGreen,
                                        foregroundColor: AppColors.white,
                                      ),
                                      child: Text(
                                        AppText.t(
                                          context,
                                          'ส่งรีวิว',
                                          'Submit',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                        if (!canComplete && !AppFeatureFlags.ratingsEnabled)
                          Text(
                            AppText.t(
                              context,
                              'ทำรายการเสร็จสิ้นแล้ว',
                              'This transaction is completed.',
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
