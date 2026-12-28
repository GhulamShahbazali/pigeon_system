import { CreatePostSchema } from '../../modules/posts/post.presentation';
import { UpdateProfileSchema } from '../../modules/social/presentation/social.presentation';
import { AddParticipantSchema } from '../../modules/tournaments/presentation/tournament.schemas';

const uploaded = '/uploads/media/b94153fe-8c2d-4a8b-9930-53596df89ed4.jpg';

it('accepts a freshly uploaded photo everywhere one can be attached', () => {
  expect(CreatePostSchema.safeParse({ content: 'nice day', image_url: uploaded }).success).toBe(true);
  expect(UpdateProfileSchema.safeParse({ photo_url: uploaded }).success).toBe(true);
  expect(AddParticipantSchema.safeParse({ name: 'A', photo_url: uploaded }).success).toBe(true);
});

it.each([
  ['https://images.unsplash.com/photo-1?w=300', true],
  ['http://192.168.0.101:3000/uploads/media/x.jpg', true],
  ['/uploads/../.env', false],
  ['/etc/passwd', false],
  ['javascript:alert(1)', false],
  ['https://', false],
  ['', false],
])('%s → %s', (image_url, ok) => {
  expect(CreatePostSchema.safeParse({ content: 'x', image_url }).success).toBe(ok);
});
