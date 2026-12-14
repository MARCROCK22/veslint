import type { User } from '../types';
import { createClient } from './client';

/**
 * Asks for a user.
 * @deprecated use the client
 */
export default function fetchUser(): User {
	return createClient() as unknown as User;
}
