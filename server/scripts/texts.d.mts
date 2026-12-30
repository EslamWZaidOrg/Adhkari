export function textsOf(content: { adhkar: { id: string; text: string; source_text: string }[] }): Record<string, { text: string; source: string }>;
