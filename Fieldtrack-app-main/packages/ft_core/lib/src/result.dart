sealed class FtResult<T> {
  const FtResult();
  R when<R>({required R Function(T data) ok, required R Function(String message) err});
}

class FtOk<T> extends FtResult<T> {
  const FtOk(this.data);
  final T data;

  @override
  R when<R>({required R Function(T data) ok, required R Function(String message) err}) =>
      ok(data);
}

class FtErr<T> extends FtResult<T> {
  const FtErr(this.message);
  final String message;

  @override
  R when<R>({required R Function(T data) ok, required R Function(String message) err}) =>
      err(message);
}
