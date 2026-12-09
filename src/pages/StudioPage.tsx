import React from 'react';
import { useSearchParams } from 'react-router-dom';
import { QrStickerStudio } from '../components/QrStickerStudio';

export const StudioPage: React.FC = () => {
  const [searchParams] = useSearchParams();
  const slug = searchParams.get('slug') ?? undefined;

  return (
    <div className="px-4 py-4">
      <QrStickerStudio key={slug ?? 'default'} initialSlug={slug} />
    </div>
  );
};
