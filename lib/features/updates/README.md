# App Updates Feature

## Overview
The App Updates feature allows administrators to publish announcements, feature releases, and important updates to all users. Users can view these updates in the app and track which ones they've read.

## Database Structure

### Tables

#### `updates`
Stores all app updates/announcements.

```sql
CREATE TABLE updates (
  update_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  version TEXT,
  priority TEXT DEFAULT 'low' CHECK (priority IN ('low', 'medium', 'high', 'critical')),
  image_url TEXT,
  action_url TEXT,
  action_label TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### `user_updates_read`
Tracks which updates each user has read.

```sql
CREATE TABLE user_updates_read (
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  update_id UUID REFERENCES updates(id) ON DELETE CASCADE,
  read_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (user_id, update_id)
);
```

### Trigger
The database trigger `trg_update_notify` automatically notifies the app when a new update is inserted:

```sql
CREATE OR REPLACE FUNCTION notify_new_update()
RETURNS TRIGGER AS $$
BEGIN
  PERFORM pg_notify('updates_channel', row_to_json(NEW)::text);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_notify
AFTER INSERT ON updates
FOR EACH ROW EXECUTE FUNCTION notify_new_update();
```

## Features

### Real-time Updates
- Automatically receives new updates via Supabase Realtime
- No need to refresh the app manually
- Updates appear instantly when published

### Read Tracking
- Tracks which updates each user has read
- Shows unread count badge in settings
- Marks updates as read when viewed

### Priority Levels
- **Low**: General information
- **Medium**: Notable features
- **High**: Important announcements
- **Critical**: Urgent notifications

### Rich Content
- Title and detailed content
- Optional version number
- Optional image
- Optional action button with custom URL

## Usage

### For Users

1. **Access Updates**
   - Go to Settings → App Updates
   - Or navigate directly to `/updates`

2. **View Updates**
   - See all updates sorted by date
   - Unread updates are highlighted
   - Tap to view full details

3. **Mark as Read**
   - Updates are automatically marked as read when viewed
   - Use "Mark all read" to clear all unread updates

### For Administrators

To publish a new update, insert a row into the `updates` table:

```sql
INSERT INTO updates (title, description, version, priority, image_url, action_url, action_label)
VALUES (
  'New Feature: Dark Mode',
  'We''ve added a beautiful dark mode to the app! You can toggle it in Settings → App Settings.',
  '2.1.0',
  'medium',
  'https://example.com/dark-mode.png',
  'https://example.com/blog/dark-mode',
  'Learn More'
);
```

The trigger will automatically notify all connected users.

## Implementation Details

### Architecture
- **Model**: `AppUpdate` - Represents an update with all its properties
- **Repository**: `UpdatesRepository` - Handles database operations and realtime subscriptions
- **Provider**: `UpdatesProvider` - Manages state and business logic
- **Screen**: `UpdatesScreen` - Displays the updates list and details

### Realtime Subscription
The app subscribes to the `updates_channel` and listens for INSERT events on the `updates` table. When a new update is published, it's automatically added to the list.

### Offline Support
Uses the `safeApi` pattern for resilience when offline. Updates are fetched on app start and cached in memory.

## Navigation

The updates screen is accessible via:
- Route: `RouteNames.updates` (`/updates`)
- From Settings: Settings → App Settings → App Updates

## Cleanup

The `UpdatesProvider.clear()` method is called during logout to reset all state.
