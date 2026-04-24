class AppUser {
  final String name;
  final String email;
  final String? photoUrl;

  const AppUser({
    required this.name,
    required this.email,
    this.photoUrl,
  });
}
