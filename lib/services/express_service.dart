import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/runtime_channel.dart';
import '../core/supabase_client.dart';

// Generado por tool/sincronizar_portal.py: solo las operaciones del comercio.
// La autorización la decide Supabase (RPC y RLS), no esta app.

Map<String, dynamic> _asRpcMap(dynamic row) =>
    row is Map ? Map<String, dynamic>.from(row) : <String, dynamic>{};

class MerchantMpException implements Exception {
  MerchantMpException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ExpressService {
  String get userId {
    final id = supabase.auth.currentUser?.id;
    if (id == null) throw StateError('Sesión no disponible.');
    return id;
  }

  String get runtimeChannel => ExpressRuntimeChannel.name;

  Future<List<Map<String, dynamic>>> marketplaceMyMerchantAccess() async {
    final row = await supabase.rpc('marketplace_my_merchant_access');
    if (row is! List) return const [];
    return row
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<List<Map<String, dynamic>>> marketplaceMerchantOrders(
    String merchantId, {
    int limit = 50,
  }) async {
    final row = await supabase.rpc(
      'marketplace_merchant_orders',
      params: {
        'p_merchant_id': merchantId,
        'p_limit': limit,
      },
    );
    if (row is! List) return const [];
    return row
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> marketplaceOrderDetail(
    String orderId,
  ) async {
    final row = await supabase.rpc(
      'marketplace_order_detail',
      params: {'p_order_id': orderId},
    );
    return row is Map
        ? Map<String, dynamic>.from(row)
        : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> marketplaceOrderReleaseState(
      String orderId) async {
    try {
      final row = await supabase.rpc(
        'marketplace_order_release_state_v1',
        params: {'p_order_id': orderId},
      );
      return row is Map
          ? Map<String, dynamic>.from(row)
          : <String, dynamic>{'applies': false};
    } catch (_) {
      return <String, dynamic>{'applies': false};
    }
  }

  Future<Map<String, dynamic>> marketplaceOrderSettlementView(
      String orderId) async {
    try {
      final row = await supabase.rpc(
        'marketplace_order_settlement_view',
        params: {'p_order_id': orderId},
      );
      return row is Map
          ? Map<String, dynamic>.from(row)
          : <String, dynamic>{'applies': false};
    } catch (_) {
      return <String, dynamic>{'applies': false};
    }
  }

  Future<Map<String, dynamic>> marketplaceAcceptTransferOrder(String orderId) async {
    final row = await supabase.rpc('marketplace_merchant_accept_transfer',
      params: {'p_order_id': orderId});
    return row is Map ? Map<String,dynamic>.from(row) : <String,dynamic>{};
  }

  Future<Map<String, dynamic>> marketplaceSendOrderMessage({
    required String orderId,
    String? body,
    String? attachmentUrl,
    String messageType = 'text',
  }) async {
    final row = await supabase.rpc(
      'marketplace_send_order_message',
      params: {
        'p_order_id': orderId,
        'p_body': body,
        'p_attachment_url': attachmentUrl,
        'p_message_type': messageType,
      },
    );
    return row is Map
        ? Map<String, dynamic>.from(row)
        : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> marketplaceReviewTransfer({
    required String orderId,
    required bool approve,
    String? note,
  }) async {
    final row = await supabase.rpc(
      'marketplace_review_transfer',
      params: {
        'p_order_id': orderId,
        'p_approve': approve,
        'p_note': note,
      },
    );
    return row is Map
        ? Map<String, dynamic>.from(row)
        : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> marketplaceSetOrderStatus({
    required String orderId,
    required String status,
  }) async {
    final row = await supabase.rpc(
      'marketplace_order_set_status',
      params: {
        'p_order_id': orderId,
        'p_status': status,
      },
    );
    return row is Map
        ? Map<String, dynamic>.from(row)
        : <String, dynamic>{};
  }

  Future<void> marketplaceMerchantAcceptOrder(String orderId) async {
    await supabase.rpc('marketplace_merchant_accept_order_v1',
        params: {'p_order_id': orderId});
  }

  Future<String?> marketplaceMerchantCancelOrder({
    required String orderId,
    required String reason,
    String? refund,
  }) async {
    final row = await supabase.rpc('marketplace_merchant_cancel_order_v1',
        params: {
          'p_order_id': orderId,
          'p_reason': reason,
          if (refund != null) 'p_refund': refund,
        });
    return row is Map ? row['refund_status']?.toString() : null;
  }

  Future<void> marketplaceMerchantSetAutoAssign(
      String merchantId, bool on) async {
    await supabase.rpc('marketplace_merchant_set_auto_assign_v1', params: {
      'p_merchant_id': merchantId,
      'p_on': on,
      'p_channel': runtimeChannel,
    });
  }

  Future<Map<String, dynamic>> marketplaceOrderRefundView(String orderId) async {
    final row = await supabase.rpc('marketplace_order_refund_view_v1',
        params: {'p_order_id': orderId});
    return Map<String, dynamic>.from(row as Map);
  }

  Future<Map<String, dynamic>> marketplaceMerchantChangePayment({
    required String orderId,
    required String method,
  }) async {
    final row = await supabase.rpc(
      'marketplace_merchant_change_payment_v1',
      params: {'p_order_id': orderId, 'p_method': method},
    );
    return row is Map
        ? Map<String, dynamic>.from(row)
        : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> marketplaceMerchantPaymentsGet(
      String merchantId) async {
    try {
      final row = await supabase.rpc('marketplace_merchant_payments_get',
          params: {'p_merchant_id': merchantId, 'p_channel': runtimeChannel});
      return _asRpcMap(row);
    } catch (_) {
      return <String, dynamic>{'feature_enabled': false};
    }
  }

  Future<void> marketplaceMerchantPaymentsSet({
    required String merchantId,
    required bool cashEnabled,
    required bool transferEnabled,
  }) async {
    await supabase.rpc('marketplace_merchant_payments_set', params: {
      'p_merchant_id': merchantId,
      'p_cash_enabled': cashEnabled,
      'p_transfer_enabled': transferEnabled,
      'p_channel': runtimeChannel,
    });
  }

  Future<void> marketplaceMerchantBankAccountUpsert({
    required String merchantId,
    String? accountId,
    required String label,
    String? bankName,
    String? accountType,
    required String accountNumber,
    String? holderName,
    String? holderTaxId,
    String? email,
    bool active = true,
  }) async {
    await supabase.rpc('marketplace_merchant_bank_account_upsert', params: {
      'p_merchant_id': merchantId,
      'p_account_id': accountId,
      'p_label': label,
      'p_bank_name': bankName,
      'p_account_type': accountType,
      'p_account_number': accountNumber,
      'p_holder_name': holderName,
      'p_holder_tax_id': holderTaxId,
      'p_email': email,
      'p_active': active,
      'p_channel': runtimeChannel,
    });
  }

  Future<void> marketplaceMerchantBankAccountDelete(
      String merchantId, String accountId) async {
    await supabase.rpc('marketplace_merchant_bank_account_delete', params: {
      'p_merchant_id': merchantId,
      'p_account_id': accountId,
      'p_channel': runtimeChannel,
    });
  }

  Future<Map<String, dynamic>> marketplaceMerchantSendBankAccount({
    required String orderId,
    required String accountId,
  }) async {
    final row = await supabase.rpc('marketplace_merchant_send_bank_account',
        params: {
          'p_order_id': orderId,
          'p_account_id': accountId,
          'p_channel': runtimeChannel,
        });
    return _asRpcMap(row);
  }

  Future<void> marketplaceMerchantQuickReplyUpsert({
    required String merchantId,
    String? replyId,
    required String body,
  }) async {
    await supabase.rpc('marketplace_merchant_quick_reply_upsert', params: {
      'p_merchant_id': merchantId,
      'p_reply_id': replyId,
      'p_body': body,
      'p_channel': runtimeChannel,
    });
  }

  Future<void> marketplaceMerchantQuickReplyDelete(
      String merchantId, String replyId) async {
    await supabase.rpc('marketplace_merchant_quick_reply_delete', params: {
      'p_merchant_id': merchantId,
      'p_reply_id': replyId,
      'p_channel': runtimeChannel,
    });
  }

  Future<Map<String, dynamic>> marketplaceMerchantMpStatus(
      String merchantId) async {
    try {
      final row = await supabase.rpc('marketplace_merchant_mp_status',
          params: {'p_merchant_id': merchantId, 'p_channel': runtimeChannel});
      final status = _asRpcMap(row);
      if (status['available'] == true) {
        // Si la Edge no responde o aún no tiene las claves, queda la clave a mano.
        try {
          final edge = await _merchantMpCall('status', merchantId);
          status['oauth_available'] = edge['oauth_available'] == true;
        } catch (_) {}
      }
      return status;
    } catch (_) {
      return <String, dynamic>{'feature_enabled': false, 'available': false};
    }
  }

  Future<Map<String, dynamic>> _merchantMpCall(
      String action, String merchantId, [Map<String, dynamic>? extra]) async {
    try {
      final response = await supabase.functions.invoke('merchant-mercadopago',
          body: {
            'action': action,
            'merchant_id': merchantId,
            'channel': runtimeChannel,
            ...?extra,
          });
      final data = _asRpcMap(response.data);
      if (data['error'] != null) {
        throw MerchantMpException(data['error'].toString());
      }
      return data;
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map ? d['error']?.toString() : null;
      throw MerchantMpException(msg ?? 'No se pudo completar la acción.');
    }
  }

  Future<Map<String, dynamic>> marketplaceMerchantMpConnect(
          String merchantId, String accessToken) =>
      _merchantMpCall('connect', merchantId, {'access_token': accessToken});

  Future<String> marketplaceMerchantMpAuthorizeUrl(String merchantId) async {
    final data = await _merchantMpCall('oauth_start', merchantId);
    return data['url']?.toString() ?? '';
  }

  Future<void> marketplaceMerchantMpDisconnect(String merchantId) async {
    await _merchantMpCall('disconnect', merchantId);
  }

  Future<Map<String, dynamic>> marketplaceProductEditorSave({
    required String merchantId,
    String? productId,
    required String categoryId,
    required String name,
    required String description,
    required num price,
    required bool active,
    required String imageUrl,
    required bool isFeatured,
    num? promoPrice,
    DateTime? promoStart,
    DateTime? promoEnd,
    String? promoLabel,
  }) async {
    final row = await supabase.rpc('marketplace_product_editor_save', params: {
      'p_merchant_id': merchantId,
      'p_product_id': productId,
      'p_category_id': categoryId,
      'p_name': name,
      'p_description': description,
      'p_price': price,
      'p_active': active,
      'p_image_url': imageUrl,
      'p_is_featured': isFeatured,
      'p_promo_price': promoPrice,
      'p_promo_start_at': promoStart?.toUtc().toIso8601String(),
      'p_promo_end_at': promoEnd?.toUtc().toIso8601String(),
      // Vacío quita la etiqueta; null (no enviado) la deja como está.
      if (promoLabel != null) 'p_promo_label': promoLabel,
      'p_channel': runtimeChannel,
    });
    return _asRpcMap(row);
  }

  Future<Map<String, dynamic>> marketplaceProductEditorGroupUpsert({
    required String merchantId,
    required String productId,
    String? groupId,
    required String name,
    required bool required,
    required int min,
    required int max,
    required int free,
    required bool active,
    required List<Map<String, dynamic>> options,
  }) async {
    final row = await supabase
        .rpc('marketplace_product_editor_group_upsert', params: {
      'p_merchant_id': merchantId,
      'p_product_id': productId,
      'p_group_id': groupId,
      'p_name': name,
      'p_required': required,
      'p_min': min,
      'p_max': max,
      'p_free': free,
      'p_active': active,
      'p_options': options,
      'p_channel': runtimeChannel,
    });
    return _asRpcMap(row);
  }

  Future<Map<String, dynamic>> marketplaceProductEditorGroupDelete(
      String merchantId, String groupId) async {
    final row = await supabase
        .rpc('marketplace_product_editor_group_delete', params: {
      'p_merchant_id': merchantId,
      'p_group_id': groupId,
      'p_channel': runtimeChannel,
    });
    return _asRpcMap(row);
  }

  Future<Map<String, dynamic>> marketplaceProductEditorGroupsReorder(
      String merchantId, String productId, List<String> groupIds) async {
    final row = await supabase
        .rpc('marketplace_product_editor_groups_reorder', params: {
      'p_merchant_id': merchantId,
      'p_product_id': productId,
      'p_group_ids': groupIds,
      'p_channel': runtimeChannel,
    });
    return _asRpcMap(row);
  }

  Future<void> marketplaceProductEditorSetRecommended(
      String merchantId, String productId, List<String> ids) async {
    await supabase.rpc('marketplace_product_editor_set_recommended', params: {
      'p_merchant_id': merchantId,
      'p_product_id': productId,
      'p_recommended_ids': ids,
      'p_channel': runtimeChannel,
    });
  }

  Future<Map<String, dynamic>> marketplaceProductEditorGet(
      String merchantId, String? productId) async {
    try {
      final row = await supabase.rpc('marketplace_product_editor_get', params: {
        'p_merchant_id': merchantId,
        'p_product_id': productId,
        'p_channel': runtimeChannel,
      });
      return _asRpcMap(row);
    } catch (_) {
      return <String, dynamic>{'feature_enabled': false};
    }
  }

  Future<Map<String, dynamic>> marketplaceDriverSettlementCheck({
    required String orderId,
    required String kind,
    required bool ok,
  }) async {
    final row = await supabase.rpc(
      'marketplace_driver_settlement_check',
      params: {'p_order_id': orderId, 'p_kind': kind, 'p_ok': ok},
    );
    return row is Map
        ? Map<String, dynamic>.from(row)
        : <String, dynamic>{};
  }

  Future<void> sendMessage({
    String? tripId,
    String? deliveryId,
    required String body,
  }) async {
    await supabase.from('service_messages').insert({
      'trip_id': tripId,
      'delivery_id': deliveryId,
      'sender_id': userId,
      'body': body.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> supportMessages() async {
    final rows = await supabase
        .from('support_messages')
        .select('sender_role,body')
        .eq('user_id', userId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendSupportMessage(String body) async {
    final text = body.trim();
    if (text.isEmpty) return;
    await supabase.from('support_messages').insert({
      'user_id': userId,
      'sender_id': userId,
      'sender_role': 'user',
      'body': text,
      'read_by_user': true,
      'read_by_admin': false,
    });
  }
}
