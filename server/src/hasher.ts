import { DurableObject } from 'cloudflare:workers';
import { hex, sha256 } from './http';

/** The most PBKDF2 iterations one WebCrypto call may ask for on Workers. */
export const ITERATIONS = 100_000;
/** The output of one call is the input of the next: 600,000 iterations in all. */
export const ROUNDS = 6;

export async function pbkdf2(password: string, salt: Uint8Array<ArrayBuffer>, iterations: number, rounds: number): Promise<string> {
  let input: ArrayBuffer | Uint8Array<ArrayBuffer> = new TextEncoder().encode(password);
  for (let i = 0; i < rounds; i++) {
    const key = await crypto.subtle.importKey('raw', input, 'PBKDF2', false, ['deriveBits']);
    input = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations }, key, 256);
  }
  return hex(input);
}

/** Stores nothing. It exists for its CPU allowance. */
export class Hasher extends DurableObject {
  digest(bytes: Uint8Array<ArrayBuffer>): Promise<string> {
    return sha256(bytes);
  }

  derive(password: string, salt: Uint8Array<ArrayBuffer>, iterations: number, rounds: number): Promise<string> {
    return pbkdf2(password, salt, iterations, rounds);
  }
}
