# Mobile Data Sync

A Flutter application that demonstrates data synchronization between Firebase Firestore and local Hive storage.

## Features

- **Firebase Authentication**: User login and registration
- **Data Synchronization**: Automatic sync from Firestore to local Hive storage
- **Offline Support**: Data is stored locally and available offline
- **Real-time Updates**: Manual sync and force refresh options
- **Performance Monitoring**: Sync timing and status indicators

## Architecture

### Data Flow

1. **Firestore** → **Data Sync Service** → **Hive Local Storage** → **UI**
2. App automatically syncs data on first launch
3. Data is displayed from local storage for fast access
4. Manual sync options available for data updates

### Key Components

- **Report Model** (`lib/models/report_model.dart`): Hive-compatible data model
- **Hive Service** (`lib/services/hive_service.dart`): Local storage operations
- **Data Sync Service** (`lib/services/data_sync_service.dart`): Firestore to Hive synchronization
- **Home Screen** (`lib/screens/home_screen.dart`): UI with sync controls and local data display

## Setup

1. **Install Dependencies**:

   ```bash
   flutter packages get
   ```

2. **Generate Hive Adapters**:

   ```bash
   flutter packages pub run build_runner build
   ```

3. **Configure Firebase**:

   - Ensure `google-services.json` is in `android/app/`
   - Firebase project is properly configured

4. **Run the App**:
   ```bash
   flutter run
   ```

## Usage

### Data Synchronization

- **Automatic Sync**: App automatically syncs data on first launch
- **Manual Sync**: Tap the sync icon (🔄) to fetch latest data from Firestore
- **Force Refresh**: Tap the refresh icon (🔄) to clear local data and re-sync

### UI Features

- **Status Bar**: Shows current sync status and last sync time
- **Local Storage Count**: Displays number of reports stored locally
- **Sync Indicators**: Visual feedback during synchronization
- **Offline Support**: Data remains available even without internet connection

## Benefits

1. **Performance**: Local data loads instantly
2. **Offline Access**: Data available without internet connection
3. **Reduced API Calls**: Minimizes Firestore requests
4. **Better UX**: Fast, responsive interface
5. **Data Persistence**: Data survives app restarts

## Dependencies

- `hive`: Local NoSQL database
- `hive_flutter`: Flutter integration for Hive
- `cloud_firestore`: Firebase Firestore client
- `firebase_core`: Firebase core functionality
- `firebase_auth`: Firebase authentication

## Development

### Adding New Fields

1. Update `Report` model in `lib/models/report_model.dart`
2. Add `@HiveField` annotations with unique IDs
3. Run `flutter packages pub run build_runner build`
4. Update sync logic if needed

### Debugging

- Check console logs for sync status and timing
- Use Flutter Inspector to examine Hive boxes
- Monitor network requests in Firebase Console

## Troubleshooting

### Common Issues

1. **Build Runner Errors**: Delete `build/` folder and re-run
2. **Hive Initialization**: Ensure `HiveService.initialize()` is called in `main()`
3. **Sync Failures**: Check Firebase configuration and network connectivity
4. **Data Not Showing**: Verify Hive boxes are properly opened and populated

### Performance Tips

- Sync data in background when possible
- Implement incremental sync for large datasets
- Use pagination for very large collections
- Consider implementing sync conflicts resolution
