class UserModel {
  String? id;
  String? fullName;
  String? email;
  String? mst;
  String? aiProfile;
  String? momoNo;
  String? bankName;
  String? bankNo;
  String? bankOwner;

  UserModel({
    this.id,
    this.fullName,
    this.email,
    this.mst,
    this.aiProfile,
    this.momoNo,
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
      aiProfile: json['ai_profile'],
      momoNo: json['momo_no'],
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
      'bank_name': bankName,
      'bank_no': bankNo,
      'bank_owner': bankOwner,
    };
  }
}