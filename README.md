# 🎓 Online Course Completion Badges

A Clarity smart contract for managing online courses and awarding completion badges on the Stacks blockchain.

## 📋 Overview

This smart contract enables instructors to create courses, students to enroll, and automatically awards verifiable badges upon completion. Perfect for educational platforms, training programs, and certification systems.

## ✨ Features

- 🏫 **Course Management**: Create and manage online courses with customizable parameters
- 👨‍🎓 **Student Enrollment**: Simple enrollment system with capacity limits
- 📊 **Progress Tracking**: Instructors can track and update student progress
- 🏆 **Badge Awards**: Automatic badge generation upon course completion
- 🔐 **Verification**: Cryptographic verification of earned badges
- 📈 **Analytics**: Track course completion rates and student achievements

## 🚀 Quick Start

### Creating a Course

```clarity
(contract-call? .online-course-completion-badges create-course 
    "Blockchain 101" 
    "Introduction to blockchain technology" 
    u144  ; Duration in blocks (~1 day)
    u50   ; Max students
    "Blockchain Certificate")
```

### Enrolling in a Course

```clarity
(contract-call? .online-course-completion-badges enroll-in-course u1)
```

### Completing a Course (Instructor Only)

```clarity
(contract-call? .online-course-completion-badges complete-course u1 'ST1STUDENT...)
```

## 🔧 Contract Functions

### Public Functions

| Function | Description |
|----------|-------------|
| `create-course` | Create a new course (instructor) |
| `enroll-in-course` | Enroll in an existing course |
| `update-progress` | Update student progress (instructor only) |
| `complete-course` | Award completion badge (instructor only) |
| `deactivate-course` | Temporarily disable course enrollment |
| `reactivate-course` | Re-enable course enrollment |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-course` | Get course information |
| `get-enrollment` | Get student enrollment details |
| `get-badge` | Get badge information |
| `get-student-badge-count` | Get total badges earned by student |
| `verify-badge` | Verify badge authenticity |
| `is-course-instructor` | Check if address is course instructor |
| `has-completed-course` | Check if student completed course |

## 📊 Data Structures

### Course Structure
- Title, description, instructor
- Duration, capacity, current enrollment
- Badge type and activation status

### Badge Structure
- Student, course ID, badge type
- Earned timestamp, instructor
- Cryptographic verification hash

### Enrollment Structure
- Enrollment date, completion status
- Progress percentage, badge earned

## 🛡️ Security Features

- ✅ Instructor-only course management
- ✅ Enrollment capacity limits
- ✅ Duplicate enrollment prevention
- ✅ Cryptographic badge verification
- ✅ Course activation controls

## 📝 Usage Examples

### Full Course Lifecycle

1. **Create Course**
```clarity
;; Instructor creates a course
(contract-call? .online-course-completion-badges create-course 
    "Web3 Development" 
    "Learn to build dApps" 
    u1008  ; ~1 week
    u25 
    "Web3 Developer")
```

2. **Student Enrollment**
```clarity
;; Student enrolls in course ID 1
(contract-call? .online-course-completion-badges enroll-in-course u1)
```

3. **Progress Updates**
```clarity
;; Instructor updates progress to 75%
(contract-call? .online-course-completion-badges update-progress 
    u1 
    'ST1STUDENT... 
    u75)
```

4. **Course Completion**
```clarity
;; Instructor awards completion badge
(contract-call? .online-course-completion-badges complete-course 
    u1 
    'ST1STUDENT...)
```

## 🧪 Testing

```bash
# Run contract checks
clarinet check

# Install dependencies and run tests
npm install
npm test
```

## 📄 Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only |
| u101 | Not found |
| u102 | Unauthorized |
| u103 | Already exists |
| u104 | Already completed |
| u105 | Course not active |
| u106 | Invalid instructor |
| u107 | Not enrolled |
| u108 | Invalid badge type |


## 📜 License

This project is licensed under the MIT License.

---

Built with ❤️ on Stacks Blockchain
