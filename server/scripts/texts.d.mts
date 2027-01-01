export function textsOf(content: { adhkar: { id: string; text: string; source_text: string }[] }): Record<string, { text: string; source: string }>;

export function recitersOf(catalog: { readings: { reciter: number; ar: string; en: string }[] }): Record<string, { ar: string; en: string }>;
