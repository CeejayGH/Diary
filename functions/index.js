const functions = require('firebase-functions');
const admin = require('firebase-admin');
const nodemailer = require('nodemailer');

admin.initializeApp();

// Configure your email service (using Gmail as example)
const transporter = nodemailer.createTransport({
  service: 'gmail',
  auth: {
    user: 'ceejayestabillo46@gmail.com', // Replace with your email
    pass: 'afse qjym beoi mewb' // Replace with your app password
  }
});

// Generate random 6-digit OTP
function generateOTP() {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

// Store OTP in Firestore
async function storeOTP(email, otp) {
  const otpRef = admin.firestore().collection('password_reset_otps').doc(email);
  await otpRef.set({
    otp: otp,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    expiresAt: admin.firestore.Timestamp.fromMillis(Date.now() + 10 * 60 * 1000) // 10 minutes
  });
}

// Verify OTP from Firestore
async function verifyOTP(email, otp) {
  try {
    const otpRef = admin.firestore().collection('password_reset_otps').doc(email);
    const doc = await otpRef.get();
    
    if (!doc.exists) {
      return false;
    }
    
    const data = doc.data();
    const now = admin.firestore.Timestamp.now();
    
    // Check if OTP matches and hasn't expired
    if (data.otp === otp && data.expiresAt.toMillis() > now.toMillis()) {
      // Delete OTP after successful verification
      await otpRef.delete();
      return true;
    }
    
    return false;
  } catch (error) {
    console.error('Error verifying OTP:', error);
    return false;
  }
}

// 1. Send OTP via email
exports.sendPasswordResetOTP = functions.https.onCall(async (data, context) => {
  const { email } = data;
  
  if (!email) {
    throw new functions.https.HttpsError('invalid-argument', 'Email is required');
  }
  
  try {
    // Check if user exists
    const user = await admin.auth().getUserByEmail(email);
    
    // Generate OTP
    const otp = generateOTP();
    
    // Store OTP in Firestore
    await storeOTP(email, otp);
    
    // Send email with OTP
    const mailOptions = {
      from: 'your-email@gmail.com',
      to: email,
      subject: 'Password Reset OTP',
      html: `
        <div style="font-family: Arial, sans-serif; padding: 20px;">
          <h2 style="color: #2C5252;">Password Reset Request</h2>
          <p>You have requested to reset your password.</p>
          <p>Your OTP code is:</p>
          <h1 style="color: #7ABFBF; letter-spacing: 5px;">${otp}</h1>
          <p>This code will expire in 10 minutes.</p>
          <p>If you didn't request this, please ignore this email.</p>
        </div>
      `
    };
    
    await transporter.sendMail(mailOptions);
    
    return { 
      success: true, 
      message: 'OTP sent successfully',
      otp: otp // Only for testing, remove in production
    };
    
  } catch (error) {
    console.error('Error sending OTP:', error);
    
    if (error.code === 'auth/user-not-found') {
      throw new functions.https.HttpsError('not-found', 'No user found with this email');
    }
    
    throw new functions.https.HttpsError('internal', 'Failed to send OTP');
  }
});

// 2. Reset password after OTP verification
exports.resetPasswordWithOTP = functions.https.onCall(async (data, context) => {
  const { email, otp, newPassword } = data;
  
  // Validate inputs
  if (!email || !otp || !newPassword) {
    throw new functions.https.HttpsError('invalid-argument', 'Email, OTP, and new password are required');
  }
  
  if (newPassword.length < 6) {
    throw new functions.https.HttpsError('invalid-argument', 'Password must be at least 6 characters');
  }
  
  try {
    // Verify OTP
    const isValidOTP = await verifyOTP(email, otp);
    
    if (!isValidOTP) {
      throw new functions.https.HttpsError('invalid-argument', 'Invalid or expired OTP');
    }
    
    // Get user by email
    const user = await admin.auth().getUserByEmail(email);
    
    // Update password using Admin SDK
    await admin.auth().updateUser(user.uid, {
      password: newPassword
    });
    
    // Log the password reset
    await admin.firestore().collection('password_reset_logs').add({
      email: email,
      userId: user.uid,
      resetAt: admin.firestore.FieldValue.serverTimestamp(),
      success: true
    });
    
    return { 
      success: true, 
      message: 'Password reset successfully' 
    };
    
  } catch (error) {
    console.error('Error resetting password:', error);
    
    // Log failed attempt
    await admin.firestore().collection('password_reset_logs').add({
      email: email,
      resetAt: admin.firestore.FieldValue.serverTimestamp(),
      success: false,
      error: error.message
    });
    
    if (error.code === 'auth/user-not-found') {
      throw new functions.https.HttpsError('not-found', 'User not found');
    }
    
    if (error.message.includes('Invalid or expired OTP')) {
      throw error;
    }
    
    throw new functions.https.HttpsError('internal', 'Failed to reset password');
  }
});

// 3. Optional: Clean up expired OTPs (runs daily)
exports.cleanupExpiredOTPs = functions.pubsub.schedule('every 24 hours').onRun(async (context) => {
  const now = admin.firestore.Timestamp.now();
  const otpsRef = admin.firestore().collection('password_reset_otps');
  
  const expiredOTPs = await otpsRef.where('expiresAt', '<', now).get();
  
  const batch = admin.firestore().batch();
  expiredOTPs.docs.forEach(doc => {
    batch.delete(doc.ref);
  });
  
  await batch.commit();
  console.log(`Deleted ${expiredOTPs.size} expired OTPs`);
  
  return null;
});