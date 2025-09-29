// XSS Vulnerability examples - SHOULD BE DETECTED

import React, { useState, useEffect } from 'react';

function VulnerableComponent({ userInput, htmlContent }) {
  const [content, setContent] = useState('');
  
  // VULNERABLE: Direct innerHTML usage - SHOULD BE DETECTED
  useEffect(() => {
    document.getElementById('content').innerHTML = userInput;
  }, [userInput]);
  
  // VULNERABLE: dangerouslySetInnerHTML - SHOULD BE DETECTED
  const renderHtml = () => {
    return <div dangerouslySetInnerHTML={{__html: htmlContent}} />;
  };
  
  // VULNERABLE: document.write - SHOULD BE DETECTED
  const writeToDocument = (data) => {
    document.write(`<p>User data: ${data}</p>`);
  };
  
  // VULNERABLE: eval with user input - SHOULD BE DETECTED
  const executeUserCode = (code) => {
    eval(code);
  };
  
  // VULNERABLE: Function constructor - SHOULD BE DETECTED
  const runDynamicCode = (userFunction) => {
    const fn = new Function('return ' + userFunction)();
    return fn();
  };
  
  // VULNERABLE: Setting innerHTML via property - SHOULD BE DETECTED
  const updateContent = (html) => {
    const element = document.querySelector('.content');
    element.innerHTML = html;
  };
  
  // VULNERABLE: jQuery html() with user data - SHOULD BE DETECTED  
  const jqueryUpdate = (data) => {
    $('#content').html(data);
    $('.section').html(`<h2>${data}</h2>`);
  };
  
  // More subtle XSS patterns
  const setTitle = (title) => {
    // VULNERABLE: Direct DOM manipulation - SHOULD BE DETECTED
    document.title = title; // Less obvious but still XSS risk
    document.getElementById('header').innerHTML = `<h1>${title}</h1>`;
  };
  
  // SAFE: Proper React patterns - should NOT be detected
  const SafeComponent = ({ text }) => {
    return (
      <div>
        <p>{text}</p> {/* React automatically escapes */}
        <input value={text} onChange={() => {}} />
      </div>
    );
  };
  
  return (
    <div>
      {/* SAFE: Text content is automatically escaped */}
      <p>Safe text: {userInput}</p>
      
      {/* VULNERABLE: Direct HTML rendering */}
      {renderHtml()}
      
      <div id="content"></div>
      <SafeComponent text={content} />
    </div>
  );
}

// Server-side XSS (if this were server code)
function generateHtml(userData) {
  // VULNERABLE: Direct string interpolation in HTML - SHOULD BE DETECTED
  return `
    <html>
      <body>
        <h1>Welcome ${userData.name}</h1>
        <p>Email: ${userData.email}</p>
        <script>
          var userRole = '${userData.role}';
        </script>
      </body>
    </html>
  `;
}

export default VulnerableComponent;
