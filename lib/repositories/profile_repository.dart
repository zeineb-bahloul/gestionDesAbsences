import 'package:workshop2/models/profile.dart';

abstract class ProfileRepository {
  Future<Profile?> fetchCurrentProfile();
}
