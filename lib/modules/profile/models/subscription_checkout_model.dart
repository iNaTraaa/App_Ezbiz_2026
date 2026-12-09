class BankInfoModel {
  final String bankCode;
  final String bankName;
  final String accountNumber;
  final String accountOwner;
  final String transferContent;

  BankInfoModel({
    required this.bankCode,
    required this.bankName,
    required this.accountNumber,
    required this.accountOwner,
    required this.transferContent,
  });

  factory BankInfoModel.fromJson(Map<String, dynamic> json) {
    return BankInfoModel(
      bankCode: json['bankCode'] ?? '',
      bankName: json['bankName'] ?? '',
      accountNumber: json['accountNumber'] ?? '',
      accountOwner: json['accountOwner'] ?? '',
      transferContent: json['transferContent'] ?? '',
    );
  }
}

class CheckoutResponseModel {
  final String orderCode;
  final String planId;
  final String planName;
  final int durationMonths;
  final double amount;
  final String qrUrl;
  final BankInfoModel bankInfo;
  final String expiresAt;

  CheckoutResponseModel({
    required this.orderCode,
    required this.planId,
    required this.planName,
    required this.durationMonths,
    required this.amount,
    required this.qrUrl,
    required this.bankInfo,
    required this.expiresAt,
  });

  factory CheckoutResponseModel.fromJson(Map<String, dynamic> json) {
    return CheckoutResponseModel(
      orderCode: json['orderCode'] ?? '',
      planId: json['planId'] ?? '',
      planName: json['planName'] ?? '',
      durationMonths: json['durationMonths'] ?? 1,
      amount:
          (json['amount'] != null) ? (json['amount'] as num).toDouble() : 0.0,
      qrUrl: json['qrUrl'] ?? '',
      bankInfo: BankInfoModel.fromJson(json['bankInfo'] ?? {}),
      expiresAt: json['expiresAt'] ?? '',
    );
  }
}

class CurrentPlanDetailsModel {
  final String planId;
  final String name;
  final double price;
  final int durationMonths;
  final String description;
  final List<String> features;
  final bool isPopular;

  CurrentPlanDetailsModel({
    required this.planId,
    required this.name,
    required this.price,
    required this.durationMonths,
    required this.description,
    required this.features,
    required this.isPopular,
  });

  factory CurrentPlanDetailsModel.fromJson(Map<String, dynamic> json) {
    var rawFeatures = json['features'];
    List<String> parsedFeatures = [];
    if (rawFeatures is List) {
      parsedFeatures = rawFeatures.map((e) => e.toString()).toList();
    }

    return CurrentPlanDetailsModel(
      planId: json['planId'] ?? '',
      name: json['name'] ?? '',
      price: (json['price'] != null) ? (json['price'] as num).toDouble() : 0.0,
      durationMonths: json['durationMonths'] ?? 1,
      description: json['description'] ?? '',
      features: parsedFeatures,
      isPopular: json['isPopular'] ?? false,
    );
  }
}

class MySubscriptionStatusModel {
  final String userId;
  final String email;
  final String fullName;
  final String planType;
  final String status;
  final String expiresAt;
  final int daysRemaining;
  final bool hasActivePlan;
  final CurrentPlanDetailsModel? currentPlanDetails;

  MySubscriptionStatusModel({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.planType,
    required this.status,
    required this.expiresAt,
    required this.daysRemaining,
    required this.hasActivePlan,
    this.currentPlanDetails,
  });

  factory MySubscriptionStatusModel.fromJson(Map<String, dynamic> json) {
    return MySubscriptionStatusModel(
      userId: json['userId'] ?? '',
      email: json['email'] ?? '',
      fullName: json['fullName'] ?? '',
      planType: json['planType'] ?? 'trial',
      status: json['status'] ?? 'expired',
      expiresAt: json['expiresAt'] ?? '',
      daysRemaining: json['daysRemaining'] ?? 0,
      hasActivePlan: json['hasActivePlan'] ?? (json['status'] == 'active'),
      currentPlanDetails: json['currentPlanDetails'] != null
          ? CurrentPlanDetailsModel.fromJson(json['currentPlanDetails'])
          : null,
    );
  }
}
