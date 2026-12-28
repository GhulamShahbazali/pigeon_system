import { z } from 'zod';
import { mediaUrl } from '../../../shared/validation/media-url';

export const UpdateProfileSchema = z.object({
  display_name: z.string().min(1).max(60).optional(),
  username: z
    .string()
    .trim()
    .min(3)
    .max(30)
    .regex(/^[a-zA-Z0-9_]+$/, 'Only letters, numbers and underscores')
    .optional(),
  bio: z.string().max(500).optional(),
  city: z.string().max(80).optional(),
  photo_url: mediaUrl().optional(),
});
export type UpdateProfileDto = z.infer<typeof UpdateProfileSchema>;

export function userCard(u: any) {
  return {
    id: u.id,
    display_name: u.displayName,
    username: u.username,
    photo_url: u.photoUrl,
    city: u.city,
    country_code: u.countryCode,
    stats: { follower_count: u.followerCount, following_count: u.followingCount },
  };
}

export function profileResponse(v: any, isOnline = false) {
  return {
    ...userCard(v.user),
    bio: v.user.bio,
    created_at: v.user.createdAt.toISOString(),
    stats: {
      follower_count: v.user.followerCount,
      following_count: v.user.followingCount,
      tournament_count: v.tournamentCount,
      post_count: v.postCount,
    },
    is_following: v.isFollowing,
    is_blocked: v.isBlocked,
    is_online: isOnline,
  };
}
