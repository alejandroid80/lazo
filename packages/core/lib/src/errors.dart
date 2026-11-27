class SyncException implements Exception {
  final int statusCode;
  final String message;

  const SyncException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class UnauthorizedException extends SyncException {
  const UnauthorizedException(String message) : super(401, message);
}

class NotFoundException extends SyncException {
  const NotFoundException(String message) : super(404, message);
}

class ConflictException extends SyncException {
  const ConflictException(String message) : super(409, message);
}

class UnprocessableException extends SyncException {
  const UnprocessableException(String message) : super(422, message);
}
