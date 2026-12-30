import { SafetyConfig, SafetyStep } from '@prisma/client';

type Ladder = Pick<SafetyConfig, 'firstStep' | 'secondStep' | 'thirdStep'>;

/** What happens to someone who was already found guilty [strikes] times. */
export const nextStep = (c: Ladder, strikes: number): SafetyStep =>
  strikes <= 0 ? c.firstStep : strikes === 1 ? c.secondStep : c.thirdStep;

export const STEP_DAYS: Partial<Record<SafetyStep, number>> = { suspend_1: 1, suspend_7: 7, suspend_30: 30 };
