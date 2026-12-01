const db = require('../config/db');

/**
 * Get current authenticated user profile
 * GET /api/users/me
 */
const getProfile = async (req, res) => {
  try {
    const userId = req.userId;

    const userResult = await db.query(
      'SELECT id, full_name, email, phone, preferred_language, created_at, updated_at FROM users WHERE id = $1',
      [userId]
    );

    if (userResult.rows.length === 0) {
      return res.status(404).json({
        message: 'User profile not found.',
      });
    }

    const user = userResult.rows[0];

    res.status(200).json({
      user: {
        id: user.id,
        fullName: user.full_name,
        full_name: user.full_name,
        email: user.email,
        phone: user.phone,
        preferredLanguage: user.preferred_language || 'en',
        preferred_language: user.preferred_language || 'en',
        createdAt: user.created_at,
        created_at: user.created_at,
        updatedAt: user.updated_at,
        updated_at: user.updated_at,
      },
    });
  } catch (error) {
    console.error('Get Profile Error:', error.message);
    res.status(500).json({
      message: 'Server error while fetching profile. Please try again later.',
    });
  }
};

/**
 * Update authenticated user profile
 * PUT /api/users/me
 */
const updateProfile = async (req, res) => {
  try {
    const userId = req.userId;
    const { fullName, email, phone } = req.body;

    // Fetch existing user
    const existingUserRes = await db.query('SELECT * FROM users WHERE id = $1', [userId]);
    if (existingUserRes.rows.length === 0) {
      return res.status(404).json({
        message: 'User profile not found.',
      });
    }

    const currentProfile = existingUserRes.rows[0];

    // Determine target values (preserve existing if not provided)
    const targetName = fullName !== undefined ? fullName : (req.body.full_name !== undefined ? req.body.full_name : undefined);
    const newFullName = targetName !== undefined ? targetName.trim() : currentProfile.full_name;
    const newEmail = email !== undefined ? email.trim().toLowerCase() : currentProfile.email;
    const newPhone = phone !== undefined ? (phone ? phone.trim() : null) : currentProfile.phone;

    if (!newFullName) {
      return res.status(400).json({
        message: 'Full name cannot be empty.',
      });
    }

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(newEmail)) {
      return res.status(400).json({
        message: 'Invalid email address format.',
      });
    }

    // Check if new email conflicts with another user
    if (newEmail !== currentProfile.email) {
      const emailCheck = await db.query('SELECT id FROM users WHERE email = $1 AND id != $2', [
        newEmail,
        userId,
      ]);
      if (emailCheck.rows.length > 0) {
        return res.status(409).json({
          message: 'An account with this email address already exists.',
        });
      }
    }

    const targetLang = req.body.preferredLanguage !== undefined ? req.body.preferredLanguage : req.body.preferred_language;
    const newLang = (targetLang && ['en', 'hi', 'gu'].includes(targetLang.trim())) ? targetLang.trim() : currentProfile.preferred_language || 'en';

    // Execute update
    const updateResult = await db.query(
      `UPDATE users
       SET full_name = $1, email = $2, phone = $3, preferred_language = $4, updated_at = CURRENT_TIMESTAMP
       WHERE id = $5
       RETURNING id, full_name, email, phone, preferred_language, created_at, updated_at`,
      [newFullName, newEmail, newPhone, newLang, userId]
    );

    const updatedUser = updateResult.rows[0];

    res.status(200).json({
      message: 'Profile updated successfully.',
      user: {
        id: updatedUser.id,
        fullName: updatedUser.full_name,
        full_name: updatedUser.full_name,
        email: updatedUser.email,
        phone: updatedUser.phone,
        preferredLanguage: updatedUser.preferred_language || 'en',
        preferred_language: updatedUser.preferred_language || 'en',
        createdAt: updatedUser.created_at,
        created_at: updatedUser.created_at,
        updatedAt: updatedUser.updated_at,
        updated_at: updatedUser.updated_at,
      },
    });
  } catch (error) {
    console.error('Update Profile Error:', error.message);
    res.status(500).json({
      message: 'Server error while updating profile. Please try again later.',
    });
  }
};

/**
 * Delete authenticated user account and all cascaded personal data
 * DELETE /api/users/me
 */
const deleteAccount = async (req, res) => {
  try {
    const userId = req.userId;
    const deleted = await db.query(
      'DELETE FROM users WHERE id = $1 RETURNING id',
      [userId]
    );
    if (deleted.rows.length === 0) {
      return res.status(404).json({ message: 'User account not found.' });
    }
    return res.status(200).json({
      success: true,
      message: 'Account and associated personal data deleted permanently.',
    });
  } catch (error) {
    console.error('Delete Account Error:', error.message);
    return res.status(500).json({
      message: 'Server error while deleting account. Please try again later.',
    });
  }
};

module.exports = {
  getProfile,
  updateProfile,
  deleteAccount,
};
