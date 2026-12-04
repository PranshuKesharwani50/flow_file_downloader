## 1.0.0

* Initial stable release of Flow File Downloader.
* Added native Android and iOS download support.
* Added file downloads using a simple Dart API.
* Added sequential download queue management.
* Added download progress, speed, and remaining time tracking.
* Added pause, resume, cancel, cancel all, and retry functionality.
* Added support for custom HTTP headers.
* Added custom file names and download directories.
* Added overwrite support for existing files.
* Added real-time download status updates through FlowDownloaderBuilder.
* Added automatic removal of completed tasks from the active download list.
* Added manual task removal using `removeTask()`.

### Permissions and Storage

**Android**
* Uses the device's Downloads directory by default.
* Custom directory support is subject to Android storage restrictions.
* No folder picker is included.
* Additional storage permissions may be required depending on the Android version and target directory.

**iOS**
* Uses the app's Documents/Downloads directory by default.
* Custom directories must be accessible within the app's sandbox.
* Enable `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` in the host app's `Info.plist` to access Documents files through the Files app.
* No additional download permission is required for normal app-sandbox downloads.