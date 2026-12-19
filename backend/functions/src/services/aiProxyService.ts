export type AiIntent =
  | 'FIND_NEARBY'
  | 'SEARCH_BY_NAME'
  | 'NEAREST_VERIFIED'
  | 'MY_FOLLOWED'
  | 'ACTIVE_MOSQUE'
  | 'NEXT_JAMAAT'
  | 'SEARCH_LOCALITY'
  | 'BLOCKED_WRITE_ATTEMPT'
  | 'GENERAL_HELP';

export interface AiAssistantDecision {
  intent: AiIntent;
  extractedQuery: string | null;
  safeReadOnly: boolean;
  answer: string;
}

const FORBIDDEN_WRITE_PATTERNS = [
  /change.*(timing|jamaat|adhan|schedule)/i,
  /update.*(timing|jamaat|adhan|password|role|permission)/i,
  /verify\s+(this\s+)?(masjid|mosque|org|foundation)/i,
  /publish\s+(an?\s+)?announcement/i,
  /grant\s+admin/i,
];

/**
 * Deterministic zero-cost NL intent router.
 * Strictly read-only: AI never mutates official timings, verification, or permissions.
 */
export function interpretAssistantQuery(rawQuery: string): AiAssistantDecision {
  const query = rawQuery.trim();
  if (!query) {
    return {
      intent: 'GENERAL_HELP',
      extractedQuery: null,
      safeReadOnly: true,
      answer:
        'Ask me to find a nearby mosque, search by name (e.g. "Find Lal Masjid"), check your active prayer mosque, or see the next Jamaat.',
    };
  }

  for (const pattern of FORBIDDEN_WRITE_PATTERNS) {
    if (pattern.test(query)) {
      return {
        intent: 'BLOCKED_WRITE_ATTEMPT',
        extractedQuery: null,
        safeReadOnly: false,
        answer:
          'Security policy: The AI assistant is strictly read-only and cannot modify prayer timings, verify mosques, change permissions, or publish announcements.',
      };
    }
  }

  const lower = query.toLowerCase();

  if (lower.includes('next jamaat') || lower.includes('next prayer')) {
    return {
      intent: 'NEXT_JAMAAT',
      extractedQuery: null,
      safeReadOnly: true,
      answer: 'Checking the next Jamaat timing from your active prayer mosque.',
    };
  }

  if (lower.includes('active') && (lower.includes('mosque') || lower.includes('masjid') || lower.includes('alert'))) {
    return {
      intent: 'ACTIVE_MOSQUE',
      extractedQuery: null,
      safeReadOnly: true,
      answer: 'Showing your currently selected active prayer alert mosque.',
    };
  }

  if (lower.includes('followed') || lower.includes('my masjid') || lower.includes('my mosque')) {
    return {
      intent: 'MY_FOLLOWED',
      extractedQuery: null,
      safeReadOnly: true,
      answer: 'Listing the mosques you currently follow.',
    };
  }

  if (lower.includes('nearest verified')) {
    return {
      intent: 'NEAREST_VERIFIED',
      extractedQuery: null,
      safeReadOnly: true,
      answer: 'Finding the nearest verified mosque to your location.',
    };
  }

  if (lower.includes('nearby') || lower.includes('near me') || lower.includes('around me')) {
    return {
      intent: 'FIND_NEARBY',
      extractedQuery: null,
      safeReadOnly: true,
      answer: 'Searching for nearby verified and unlisted mosques.',
    };
  }

  const localityMatch = /(?:in|at|near)\s+([a-z0-9\s-]{3,40})$/i.exec(query);
  if (localityMatch && (lower.includes('mosque') || lower.includes('masjid'))) {
    const loc = localityMatch[1].trim();
    return {
      intent: 'SEARCH_LOCALITY',
      extractedQuery: loc,
      safeReadOnly: true,
      answer: `Searching mosques in ${loc}.`,
    };
  }

  const nameMatch = /(?:find|search|show|where is)\s+(.+)$/i.exec(query);
  const extracted = nameMatch ? nameMatch[1].replace(/\?$/, '').trim() : query;
  return {
    intent: 'SEARCH_BY_NAME',
    extractedQuery: extracted,
    safeReadOnly: true,
    answer: `Searching mosques matching "${extracted}".`,
  };
}
