import { Dimensions } from 'react-native';

const BASE_WIDTH = 390;
const BASE_HEIGHT = 844;

const clamp = (value: number, min: number, max: number) =>
  Math.min(Math.max(value, min), max);

const windowDimensions = Dimensions.get('window');
const width = windowDimensions.width;
const height = windowDimensions.height;

const widthRatio = width / BASE_WIDTH;
const heightRatio = height / BASE_HEIGHT;
const shortRatio = Math.min(widthRatio, heightRatio);
const horizontalScale = clamp(widthRatio, 0.85, 1.2);
const spacingScale = clamp(widthRatio, 0.85, 1.2);
const fontScale = clamp(shortRatio, 0.88, 1.12);

export const layout = {
  width,
  height,
  isCompact: width < 360 || height < 640,
  isLarge: width >= 430,
  isTablet: Math.min(width, height) >= 600,
};

export const scaleSize = (value: number, factor = 0.5) => {
  const scaled = value + (value * horizontalScale - value) * factor;
  return Math.round(scaled * 100) / 100;
};

export const scaleFont = (value: number) =>
  Math.round(value * fontScale * 10) / 10;

export const scaleSpacing = (value: number) =>
  Math.round(value * spacingScale * 10) / 10;
