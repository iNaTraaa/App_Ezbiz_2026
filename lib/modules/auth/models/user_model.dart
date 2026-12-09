import 'dart:convert';

class UserSubscriptionModel {
  String? planType;
  String? status;

  UserSubscriptionModel({
    this.planType,
    this.status,
  });

  factory UserSubscriptionModel.fromJson(Map<String, dynamic> json) {
    return UserSubscriptionModel(
      planType: json['planType'] ??
          json['plan_type'] ??
          json['planId'] ??
          json['plan_id'] ??
          json['type'],
      status: json['status'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'planType': planType,
      'status': status,
    };
  }
}

class UserModel {
  String? id;
  String? fullName;
  String? email;
  String? mst;
  String? aiProfile;
  String? businessType;
  String? momoNo;
  String? momoOwner;
  String? bankName;
  String? bankNo;
  String? bankOwner;
  String? role;
  bool? isActive;
  UserSubscriptionModel? subscription;
  String? get uid => id;

  UserModel({
    this.id,
    this.fullName,
    this.email,
    this.mst,
    this.aiProfile,
    this.businessType,
    this.momoNo,
    this.momoOwner,
    this.bankName,
    this.bankNo,
    this.bankOwner,
    this.role,
    this.isActive,
    this.subscription,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? json['_id'],
      fullName: json['fullName'],
      email: json['email'],
      mst: json['mst'],
      aiProfile: json['ai_profile'] is Map
          ? jsonEncode(json['ai_profile'])
          : json['ai_profile'],
      businessType: json['activeBusinessType'] ??
          json['business_type'] ??
          json['businessType'] ??
          json['business_model'] ??
          json['businessModel'],
      momoNo: json['momo_no'],
      momoOwner: json['momo_owner'],
      bankName: json['bank_name'],
      bankNo: json['bank_no'],
      bankOwner: json['bank_owner'],
      role: json['role'],
      isActive: json['isActive'] != null ? (json['isActive'] == true) : true,
      subscription: json['subscription'] != null
          ? (json['subscription'] is Map
              ? UserSubscriptionModel.fromJson(
                  Map<String, dynamic>.from(json['subscription']))
              : (json['subscription'] is String &&
                      json['subscription'].toString().trim().startsWith('{')
                  ? UserSubscriptionModel.fromJson(
                      Map<String, dynamic>.from(jsonDecode(json['subscription'])))
                  : UserSubscriptionModel(
                      planType: json['subscription'].toString())))
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'email': email,
      'mst': mst,
      'ai_profile': aiProfile,
      'business_type': businessType,
      'activeBusinessType': businessType,
      'momo_no': momoNo,
      'momo_owner': momoOwner,
      'bank_name': bankName,
      'bank_no': bankNo,
      'bank_owner': bankOwner,
      'role': role,
      'isActive': isActive,
      'subscription': subscription?.toJson(),
    };
  }

  // Chuyển từ JSON sang Object (for Firestore compatibility)
  factory UserModel.fromMap(Map<String, dynamic> data, String documentId) {
    return UserModel(
      id: documentId,
      email: data['email'] ?? '',
      fullName: data['fullName'] ?? '',
      mst: data['mst'] ?? '',
      aiProfile: data['ai_profile'],
      businessType: data['activeBusinessType'] ??
          data['business_type'] ??
          data['businessType'] ??
          data['business_model'] ??
          data['businessModel'],
      momoNo: data['momo_no'],
      momoOwner: data['momo_owner'],
      bankName: data['bank_name'],
      bankNo: data['bank_no'],
      bankOwner: data['bank_owner'],
      role: data['role'],
      isActive: data['isActive'] != null ? (data['isActive'] == true) : true,
      subscription: data['subscription'] != null
          ? (data['subscription'] is Map
              ? UserSubscriptionModel.fromJson(
                  Map<String, dynamic>.from(data['subscription']))
              : (data['subscription'] is String &&
                      data['subscription'].toString().trim().startsWith('{')
                  ? UserSubscriptionModel.fromJson(
                      Map<String, dynamic>.from(jsonDecode(data['subscription'])))
                  : UserSubscriptionModel(
                      planType: data['subscription'].toString())))
          : null,
    );
  }
  
  Map<String, dynamic> toMap() {
    return toJson();
  }
}
