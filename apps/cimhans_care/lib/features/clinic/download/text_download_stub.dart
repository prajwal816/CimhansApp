/// Whether this platform can save a downloaded file. Only the web app can, for now.
bool get canDownloadText => false;

/// Saves [text] as a file called [fileName]; not available on this platform.
void downloadText(String fileName, String text, {required String mimeType}) =>
    throw UnsupportedError('Downloads are available in the web app only.');
