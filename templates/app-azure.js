// Azure Functions Configuration
const config = { apiBase: 'API_BASE_PLACEHOLDER' };

// Initialize the application
document.addEventListener('DOMContentLoaded', function() {
    showStatus('✅ Ready to test MagicLink functionality', 'success');
    document.getElementById('sendBtn').disabled = false;
    document.getElementById('email').focus();
});

function showStatus(message, type = 'info') {
    const statusDiv = document.getElementById('status');
    statusDiv.textContent = message;
    statusDiv.className = 'status ' + type;
}

function moveToNext(input, nextIndex) {
    if (input.value.length === 1) {
        const inputs = document.querySelectorAll('.code-input');
        if (nextIndex < inputs.length) {
            inputs[nextIndex].focus();
        }
    }
}

function showResult(message, type = 'info') {
    const resultDiv = document.getElementById('result');
    resultDiv.textContent = message;
    resultDiv.className = 'result ' + type;
}

// Helper function to decode JWT payload (without verification)
function decodeJWT(token) {
    try {
        const parts = token.split('.');
        if (parts.length !== 3) {
            throw new Error('Invalid JWT format');
        }
        const payload = parts[1];
        // Add padding if needed for base64 decoding
        const paddedPayload = payload + '='.repeat((4 - payload.length % 4) % 4);
        const decoded = atob(paddedPayload.replace(/-/g, '+').replace(/_/g, '/'));
        return JSON.parse(decoded);
    } catch (error) {
        console.error('Error decoding JWT:', error);
        return null;
    }
}

// Helper function to format grants for display
function formatGrants(jwtPayload) {
    if (!jwtPayload) {
        return '🔐 Grants: Unable to decode JWT token';
    }
    
    let grantsText = '🔐 Your JWT Payload:\n';
    grantsText += `   📧 Email: ${jwtPayload.email || 'N/A'}\n`;
    grantsText += `   🆔 User ID: ${jwtPayload.id || 'N/A'}\n`;
    grantsText += `   ⏰ Expires: ${jwtPayload.exp ? new Date(jwtPayload.exp * 1000).toLocaleString() : 'N/A'}\n`;
    
    if (jwtPayload.grants) {
        grantsText += `\n   🔐 Grants:\n`;
        if (jwtPayload.grants.subscription) {
            grantsText += `      📋 Subscription: ${jwtPayload.grants.subscription}\n`;
        }
        if (jwtPayload.grants.features && Array.isArray(jwtPayload.grants.features)) {
            grantsText += `      ✨ Features: ${jwtPayload.grants.features.join(', ')}\n`;
        }
        if (jwtPayload.grants.limits) {
            grantsText += `      📊 Limits:\n`;
            Object.entries(jwtPayload.grants.limits).forEach(([key, value]) => {
                const formattedKey = key.replace(/_/g, ' ').replace(/\b\w/g, l => l.toUpperCase());
                grantsText += `         • ${formattedKey}: ${value}\n`;
            });
        }
    } else {
        grantsText += `\n   💡 No grants found in JWT (basic user info only)`;
        grantsText += `\n\n   🔧 You could add grants like:`;
        grantsText += `\n      • subscription: "pro"`;
        grantsText += `\n      • features: ["api_access", "analytics"]`;
        grantsText += `\n      • limits: { api_calls: 10000 }`;
        grantsText += `\n   📝 Add these to the JWT payload in your createAccessToken function`;
    }
    
    return grantsText;
}

async function sendCode() {
    const email = document.getElementById('email').value;
    const sendBtn = document.getElementById('sendBtn');
    
    if (!email) {
        showResult('Please enter an email address', 'error');
        return;
    }
    
    sendBtn.disabled = true;
    sendBtn.textContent = 'Sending...';
    showResult('Sending magic code...', 'info');
    
    try {
        // Azure Functions uses FormData
        const formData = new FormData();
        formData.append('email', email);
        
        const response = await fetch(`${config.apiBase}/login`, {
            method: 'POST',
            body: formData
        });
        
        let result;
        try {
            const text = await response.text();
            result = text ? JSON.parse(text) : { message: 'Empty response' };
        } catch (e) {
            result = { error: 'Invalid JSON response', raw: await response.text() };
        }
        
        if (response.ok) {
            showResult(`✅ Code sent successfully!\nResponse: ${JSON.stringify(result, null, 2)}`, 'success');
            
            // Show the code verification step
            document.getElementById('emailStep').classList.add('hidden');
            document.getElementById('codeStep').classList.remove('hidden');
            document.querySelector('.code-input').focus();
        } else {
            showResult(`❌ Error sending code: ${JSON.stringify(result, null, 2)}`, 'error');
        }
    } catch (error) {
        let errorMessage = `❌ Network error: ${error.message}`;
        if (error.message.includes('CORS')) {
            errorMessage += '\n\n💡 CORS Error - The test page should be served via HTTP server.\nTry: python3 -m http.server 8000 or npx http-server';
        }
        showResult(errorMessage, 'error');
    } finally {
        sendBtn.disabled = false;
        sendBtn.textContent = 'Send Magic Code';
    }
}

async function verifyCode() {
    const email = document.getElementById('email').value;
    const codeInputs = document.querySelectorAll('.code-input');
    const code = Array.from(codeInputs).map(input => input.value).join('');
    const verifyBtn = document.getElementById('verifyBtn');
    
    if (!email) {
        showResult('Please enter an email address', 'error');
        return;
    }
    
    if (code.length !== 6) {
        showResult('Please enter the complete 6-digit code', 'error');
        return;
    }
    
    verifyBtn.disabled = true;
    verifyBtn.textContent = 'Verifying...';
    showResult('Verifying code...', 'info');
    
    try {
        // Azure Functions uses FormData
        const formData = new FormData();
        formData.append('email', email);
        formData.append('code', code);
        
        const response = await fetch(`${config.apiBase}/verify`, {
            method: 'POST',
            body: formData
        });
        
        let result;
        try {
            const text = await response.text();
            result = text ? JSON.parse(text) : { message: 'Empty response' };
        } catch (e) {
            result = { error: 'Invalid JSON response', raw: await response.text() };
        }
        
        if (response.ok) {
            // Store JWT token securely
            storeJwtToken(result.token);
            
            // Decode JWT to show actual grants
            const jwtPayload = decodeJWT(result.token);
            const grantsInfo = formatGrants(jwtPayload);
            
            showResult(`🎉 Verification successful!\n\nJWT Token:\n${result.token}\n\n${grantsInfo}\n\nFull Response:\n${JSON.stringify(result, null, 2)}`, 'success');
            
        } else {
            showResult(`❌ Verification failed: ${JSON.stringify(result, null, 2)}`, 'error');
        }
    } catch (error) {
        let errorMessage = `❌ Network error: ${error.message}`;
        if (error.message.includes('CORS')) {
            errorMessage += '\n\n💡 CORS Error - The test page should be served via HTTP server.\nTry: python3 -m http.server 8000 or npx http-server';
        }
        showResult(errorMessage, 'error');
    } finally {
        verifyBtn.disabled = false;
        verifyBtn.textContent = 'Verify Code';
    }
}

// JWT token management functions
function storeJwtToken(token) {
    // Store in sessionStorage for security (clears when browser closes)
    sessionStorage.setItem('jwt_token', token);
}

function getJwtToken() {
    return sessionStorage.getItem('jwt_token');
}

function clearJwtToken() {
    sessionStorage.removeItem('jwt_token');
}


function startOver() {
    // Clear JWT token
    clearJwtToken();
    
    // Reset the form
    document.getElementById('email').value = '';
    document.querySelectorAll('.code-input').forEach(input => input.value = '');
    
    // Hide code step, show email step
    document.getElementById('codeStep').classList.add('hidden');
    document.getElementById('emailStep').classList.remove('hidden');
    
    // Clear results
    document.getElementById('result').textContent = '';
    
    // Focus on email input
    document.getElementById('email').focus();
    
    // Reset status
    showStatus('✅ Ready to test MagicLink functionality', 'success');
}
