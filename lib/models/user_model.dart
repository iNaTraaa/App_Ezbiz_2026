import 'package:flutter/foundation.dart';

class UserModel {
  String? id;
  String? fullName;
  String? email;
  String? mst;
  String? password;

  UserModel({this.id, this.fullName, this.email, this.mst, this.password});

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['_id'],
      fullName: json['fullName'],
      email: json['email'],
      mst: json['mst'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'email': email,
      'mst': mst,
      'password': password,
      };
  }
}
