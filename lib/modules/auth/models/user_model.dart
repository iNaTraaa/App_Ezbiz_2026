import 'dart:convert';

class UserModel {
  String? id;
  String? fullName;
  String? email;
  String? mst;
  String? aiProfile;
  String? momoNo;
  String? momoOwner;
  String? bankName;
  String? bankNo;
  String? bankOwner;

  // Getter để tương thích với code cũ dùng uid
  String? get uid => id;

  UserModel({
    this.id,
    this.fullName,
    this.email,
    this.mst,
    this.aiProfile,
    this.momoNo,
    this.momoOwner,
    this.bankName,
    this.bankNo,
    this.bankOwner,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['_id'],
      fullName: json['fullName'],
      email: json['email'],
      mst: json['mst'],
      aiProfile: json['ai_profile'] is Map
          ? jsonEncode(
              json['ai_profile']) 
          : json['ai_profile'],
      momoNo: json['momo_no'],
      momoOwner: json['momo_owner'],
      bankName: json['bank_name'],
      bankNo: json['bank_no'],
      bankOwner: json['bank_owner'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'email': email,
      'mst': mst,
      'ai_profile': aiProfile,
      'momo_no': momoNo,
      'momo_owner': momoOwner,
      'bank_name': bankName,
      'bank_no': bankNo,
      'bank_owner': bankOwner,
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
      momoNo: data['momo_no'],
      momoOwner: data['momo_owner'],
      bankName: data['bank_name'],
      bankNo: data['bank_no'],
      bankOwner: data['bank_owner'],
    );
  }

  // Chuyển từ Object sang Map để lưu lên Firestore
  Map<String, dynamic> toMap() {
    return toJson();
  }
}
