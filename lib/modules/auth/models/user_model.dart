class UserModel {
  final String uid;
  final String email;
  final String fullName;
  final String? mst;

  UserModel({required this.uid, required this.email, required this.fullName, this.mst});

  // Chuyển từ JSON sang Object
  factory UserModel.fromMap(Map<String, dynamic> data, String documentId) {
    return UserModel(
      uid: documentId,
      email: data['email'] ?? '',
      fullName: data['fullName'] ?? '',
      mst: data['mst'] ?? '',
    );
  }

  // Chuyển từ Object sang Map để lưu lên Firestore
  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'fullName': fullName,
      'mst': mst,
    };
  }
}