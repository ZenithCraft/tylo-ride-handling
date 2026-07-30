import React from 'react';
import { StyleSheet, View } from 'react-native';

import { Badge, type BadgeTone } from './Badge';
import { Card } from './Card';
import { Text } from './Text';
import { useTheme } from './theme';

/** Mirrors the backend `DocumentStatus` enum exactly. */
export type DocumentStatus = 'missing' | 'uploaded' | 'approved' | 'rejected';

export interface DocumentTileProps {
  title: string;
  description?: string;
  status: DocumentStatus;
  rejectionReason?: string;
  onPress?: () => void;
  icon?: React.ReactNode;
}

const STATUS: Record<DocumentStatus, { label: string; tone: BadgeTone }> = {
  missing: { label: 'Required', tone: 'neutral' },
  uploaded: { label: 'Uploaded', tone: 'brand' },
  approved: { label: 'Approved', tone: 'success' },
  rejected: { label: 'Action needed', tone: 'danger' },
};

/**
 * A single document row in the upload step.
 *
 * A rejection shows its reason inline rather than behind a tap — the driver
 * needs to know *why* before deciding to re-shoot the photo.
 */
export function DocumentTile({
  title,
  description,
  status,
  rejectionReason,
  onPress,
  icon,
}: DocumentTileProps) {
  const t = useTheme();
  const meta = STATUS[status];

  return (
    <Card onPress={onPress} style={{ marginBottom: t.spacing['2xs'] }}>
      <View style={styles.row}>
        {icon ? <View style={{ marginRight: t.spacing['2xs'] }}>{icon}</View> : null}

        <View style={styles.body}>
          <Text variant="bodyStrong">{title}</Text>
          {description ? (
            <Text variant="caption" tone="tertiary" style={{ marginTop: 2 }}>
              {description}
            </Text>
          ) : null}
          {status === 'rejected' && rejectionReason ? (
            <Text variant="caption" tone="danger" style={{ marginTop: 6 }}>
              {rejectionReason}
            </Text>
          ) : null}
        </View>

        <Badge label={meta.label} tone={meta.tone} />
      </View>
    </Card>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', alignItems: 'center' },
  body: { flex: 1, paddingRight: 8 },
});
